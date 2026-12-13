import Foundation
import Network

/// Xử lý **một** kết nối của `SiriShortcutHTTPServer` (2026-12-13): đọc request (đầu tới `\r\n\r\n`, tối đa 16 KB; thân theo
/// `Content-Length`, hoặc `Transfer-Encoding: chunked`, hoặc tới khi bên kia đóng — tối đa 20 MB; thân `multipart/form-data`
/// thì lấy phần đầu), kiểm mã bí mật, chuyển cho `SiriShortcutJobHub`, trả JSON rồi đóng (`Connection: close`).
///
/// Không đoán được Phím tắt gửi thân kiểu gì (chưa thử máy) nên nhận cả ba kiểu khung thân; chọn "Biểu mẫu" thay vì "Tệp"
/// vẫn chạy (lấy phần đầu). Mọi callback chạy trên `hub.queue`.
///
/// Giao thức:
/// - `GET /siri/next?token=…` ⇒ `{"id":"…","text":"…"}`; không có việc trong `longPollSeconds` ⇒ `{"idle":true}` (không có
///   khoá `text` ⇒ "Nếu text có giá trị" của phím tắt sai, khỏi tạo tiếng rỗng).
/// - `POST /siri/audio?token=…&id=…`, thân = file tiếng ⇒ `{"ok":true}`; `id` cũ ⇒ `{"ok":false,"reason":"stale"}`; không
///   phải âm thanh ⇒ `{"ok":false,"reason":"not-audio"}` — đều 200 để vòng lặp của phím tắt không dừng vì lỗi HTTP.
/// - Sai mã ⇒ 403, đường dẫn lạ ⇒ 404.
final class SiriShortcutHTTPConnection: @unchecked Sendable {
    private static let maxHeaderBytes = 16 * 1024
    private static let maxBodyBytes = 20 * 1024 * 1024
    private static let headerTerminator = Data("\r\n\r\n".utf8)
    private static let lineBreak = Data("\r\n".utf8)

    private struct RequestHead {
        let method: String
        let path: String
        let query: [String: String]
        let headers: [String: String]
    }

    private enum BodyState {
        case needMore
        case complete(Data)
        case tooLarge
        case invalid
    }

    private let connection: NWConnection
    private let hub: SiriShortcutJobHub
    private var buffer = Data()
    private var head: RequestHead?
    private var responded = false

    init(connection: NWConnection, hub: SiriShortcutJobHub) {
        self.connection = connection
        self.hub = hub
    }

    func start() {
        receive()
    }

    // MARK: - Đọc request

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [self] data, _, isComplete, error in
            if let data { buffer.append(data) }
            guard error == nil else { return connection.cancel() }
            process(isComplete: isComplete)
        }
    }

    private func process(isComplete: Bool) {
        if head == nil {
            guard let end = buffer.range(of: Self.headerTerminator) else {
                if isComplete || buffer.count > Self.maxHeaderBytes { return respond(400, ["error": "bad-request"]) }
                return receive()
            }
            guard let parsed = Self.parseHead(String(decoding: buffer[buffer.startIndex..<end.lowerBound], as: UTF8.self)) else {
                return respond(400, ["error": "bad-request"])
            }
            head = parsed
            buffer = Data(buffer[end.upperBound...])
        }
        guard let head else { return }
        switch bodyState(of: head, isComplete: isComplete) {
        case .needMore:
            if isComplete { return respond(400, ["error": "incomplete-body"]) }
            receive()
        case .complete(let body):
            route(head, body: body)
        case .tooLarge:
            AppLogger.shared.log("❌ [SiriShortcut] Thân request quá lớn (> \(Self.maxBodyBytes / 1_048_576) MB)")
            respond(413, ["error": "too-large"])
        case .invalid:
            respond(400, ["error": "bad-body"])
        }
    }

    private func bodyState(of head: RequestHead, isComplete: Bool) -> BodyState {
        if head.method == "GET" || head.method == "HEAD" { return .complete(Data()) }
        if head.headers["transfer-encoding"]?.lowercased().contains("chunked") == true {
            return Self.decodeChunked(buffer)
        }
        if let lengthText = head.headers["content-length"] {
            guard let length = Int(lengthText), length >= 0 else { return .invalid }
            if length > Self.maxBodyBytes { return .tooLarge }
            return buffer.count >= length ? .complete(Data(buffer.prefix(length))) : .needMore
        }
        if buffer.count > Self.maxBodyBytes { return .tooLarge }
        return isComplete ? .complete(buffer) : .needMore
    }

    // MARK: - Định tuyến

    private func route(_ head: RequestHead, body: Data) {
        guard head.query["token"] == SiriShortcutTTSSettings.token else {
            AppLogger.shared.log("❌ [SiriShortcut] Từ chối request sai mã bí mật (\(head.method) \(head.path))")
            return respond(403, ["error": "forbidden"])
        }
        switch (head.method, head.path) {
        case ("GET", "/siri/next"):
            handlePoll()
        case ("POST", "/siri/audio"):
            let jobID = (head.query["id"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let audio = Self.multipartPayload(body, contentType: head.headers["content-type"]) ?? body
            guard !jobID.isEmpty, !audio.isEmpty else {
                AppLogger.shared.log("❌ [SiriShortcut] POST tiếng thiếu id hoặc thân rỗng (id=\(jobID), \(audio.count) byte)")
                return respond(400, ["ok": false, "reason": "missing-id-or-body"])
            }
            switch hub.handleAudio(jobID: jobID, data: audio) {
            case .delivered: respond(200, ["ok": true])
            case .unknownJob: respond(200, ["ok": false, "reason": "stale"])
            case .invalidAudio: respond(200, ["ok": false, "reason": "not-audio"])
            }
        default:
            respond(404, ["error": "not-found"])
        }
    }

    private func handlePoll() {
        let pollID = UUID()
        hub.handlePoll(pollID: pollID) { [self] job in
            guard let job else { return respond(200, ["idle": true]) }
            respond(200, ["id": job.id, "text": job.text]) { [hub] sent in
                if !sent { hub.sendFailed(jobID: job.id) }
            }
        }
        // Đang long-poll mà phím tắt bị dừng ⇒ kết nối đóng ⇒ thôi giữ chỗ (đừng giao việc cho kết nối chết).
        guard !responded else { return }
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [self] _, _, isComplete, error in
            guard !responded, isComplete || error != nil else { return }
            hub.unpark(pollID: pollID)
            connection.cancel()
        }
    }

    // MARK: - Trả lời

    private func respond(_ status: Int, _ payload: [String: Any], completion: ((Bool) -> Void)? = nil) {
        guard !responded else { return }
        responded = true
        let body = (try? JSONSerialization.data(withJSONObject: payload, options: [.withoutEscapingSlashes])) ?? Data("{}".utf8)
        let reason = [200: "OK", 400: "Bad Request", 403: "Forbidden", 404: "Not Found", 413: "Payload Too Large"][status] ?? "OK"
        var response = Data()
        response.append(Data("HTTP/1.1 \(status) \(reason)\r\n".utf8))
        response.append(Data("Content-Type: application/json; charset=utf-8\r\n".utf8))
        response.append(Data("Content-Length: \(body.count)\r\nConnection: close\r\nCache-Control: no-store\r\n\r\n".utf8))
        response.append(body)
        connection.send(content: response, completion: .contentProcessed { [connection] error in
            if let error {
                AppLogger.shared.log("⚠️ [SiriShortcut] Gửi trả lời \(status) lỗi: \(error.localizedDescription)")
            }
            completion?(error == nil)
            connection.cancel()
        })
    }

    // MARK: - Phân tích

    private static func parseHead(_ text: String) -> RequestHead? {
        let lines = text.components(separatedBy: "\r\n")
        let parts = (lines.first ?? "").split(separator: " ")
        guard parts.count >= 2 else { return nil }
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            headers[name] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        let target = String(parts[1])
        let pieces = target.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        var query: [String: String] = [:]
        if pieces.count == 2 {
            for pair in pieces[1].split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                let key = String(kv[0]).removingPercentEncoding ?? String(kv[0])
                let raw = kv.count > 1 ? String(kv[1]).replacingOccurrences(of: "+", with: " ") : ""
                query[key] = raw.removingPercentEncoding ?? raw
            }
        }
        return RequestHead(method: parts[0].uppercased(), path: String(pieces[0]), query: query, headers: headers)
    }

    private static func decodeChunked(_ data: Data) -> BodyState {
        var body = Data()
        var index = data.startIndex
        while true {
            guard let lineEnd = data.range(of: lineBreak, in: index..<data.endIndex) else { return .needMore }
            let sizeLine = String(decoding: data[index..<lineEnd.lowerBound], as: UTF8.self)
            let sizeText = sizeLine.split(separator: ";").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            guard let size = Int(sizeText, radix: 16), size >= 0 else { return .invalid }
            let chunkStart = lineEnd.upperBound
            if size == 0 { return .complete(body) }
            guard data.distance(from: chunkStart, to: data.endIndex) >= size + 2 else { return .needMore }
            let chunkEnd = data.index(chunkStart, offsetBy: size)
            body.append(data[chunkStart..<chunkEnd])
            if body.count > maxBodyBytes { return .tooLarge }
            index = data.index(chunkEnd, offsetBy: 2)
        }
    }

    /// Thân `multipart/form-data` ⇒ nội dung phần **đầu**; kiểu khác ⇒ `nil` (dùng nguyên thân).
    private static func multipartPayload(_ body: Data, contentType: String?) -> Data? {
        guard let contentType, contentType.lowercased().hasPrefix("multipart/"),
              let boundaryRange = contentType.range(of: "boundary=") else { return nil }
        let boundary = contentType[boundaryRange.upperBound...]
            .split(separator: ";").first.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")) } ?? ""
        guard !boundary.isEmpty,
              let first = body.range(of: Data("--\(boundary)".utf8)),
              let partHeadEnd = body.range(of: headerTerminator, in: first.upperBound..<body.endIndex),
              let partEnd = body.range(of: Data("\r\n--\(boundary)".utf8), in: partHeadEnd.upperBound..<body.endIndex) else {
            return nil
        }
        return Data(body[partHeadEnd.upperBound..<partEnd.lowerBound])
    }
}
