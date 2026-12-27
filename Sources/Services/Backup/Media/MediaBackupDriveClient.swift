import Foundation

/// Gọi Drive v3 cho thư mục `FreeBookMedia`. Mọi file ở đây đã mã hoá trên máy (`MediaBackupCipher`).
///
/// Yêu cầu nặng (gửi / nhận nội dung) theo công tắc "Chỉ dùng Wi-Fi".
actor MediaBackupDriveClient {
    static let shared = MediaBackupDriveClient()

    enum Failure: LocalizedError {
        case http(Int)
        case storageFull
        case cellularBlocked
        case missingSessionURL
        case invalidResponse

        var errorDescription: String? {
            switch self {
            case .http(let status): return "Google Drive trả về lỗi HTTP \(status)"
            case .storageFull: return "Google Drive đã hết dung lượng"
            case .cellularBlocked: return "Đang bật Chỉ dùng Wi-Fi, hãy nối Wi-Fi rồi thử lại"
            case .missingSessionURL: return "Google Drive không trả về địa chỉ tải lên"
            case .invalidResponse: return "Google Drive trả về dữ liệu không đọc được"
            }
        }
    }

    struct Entry: Decodable, Sendable {
        let id: String
        let name: String
        let size: String?
        let createdTime: String?
        let description: String?
    }

    enum UploadStep: Sendable {
        case completed(Entry)
        case continueFrom(Int64)
        /// Địa chỉ tải lên hết hạn ⇒ phải tạo lượt mới.
        case expired
    }

    private struct ListResponse: Decodable {
        let files: [Entry]?
        let nextPageToken: String?
    }

    static let folderName = "FreeBookMedia"
    static let vaultFileName = "khoa.json"
    private static let fields = "id,name,size,createdTime,description"
    private static let maxRetries = 3

    private var cachedFolderId: String?

    private init() {}

    func resetCache() { cachedFolderId = nil }

    // MARK: - Danh sách

    func list() async throws -> [Entry] {
        let folder = try await folderId()
        var result: [Entry] = []
        var pageToken: String?
        repeat {
            var query = [
                "q": "'\(folder)' in parents and trashed=false",
                "fields": "nextPageToken,files(\(Self.fields))",
                "orderBy": "createdTime",
                "pageSize": "500"
            ]
            query["pageToken"] = pageToken
            let data = try await send(try await request(GoogleDriveConfiguration.filesEndpoint, query: query)).data
            let page = try JSONDecoder().decode(ListResponse.self, from: data)
            result += page.files ?? []
            pageToken = page.nextPageToken
        } while pageToken != nil
        return result
    }

    func delete(fileId: String) async throws {
        var deletion = try await request("\(GoogleDriveConfiguration.filesEndpoint)/\(fileId)")
        deletion.httpMethod = "DELETE"
        do {
            _ = try await send(deletion)
        } catch Failure.http(404) {
            return
        }
    }

    // MARK: - File nhỏ (khoá)

    func readSmallFile(id: String) async throws -> Data {
        try await send(try await request("\(GoogleDriveConfiguration.filesEndpoint)/\(id)", query: ["alt": "media"])).data
    }

    /// `replacing` khác `nil` ⇒ ghi đè nội dung file đó.
    func writeSmallFile(name: String, data: Data, replacing fileId: String?) async throws {
        let target: String
        if let fileId {
            target = fileId
        } else {
            var creation = try await request(GoogleDriveConfiguration.filesEndpoint, query: ["fields": "id"])
            creation.httpMethod = "POST"
            creation.setValue("application/json", forHTTPHeaderField: "Content-Type")
            creation.httpBody = try JSONSerialization.data(withJSONObject: ["name": name, "parents": [try await folderId()]])
            target = try JSONDecoder().decode(GoogleDriveFile.CreateResponse.self, from: try await send(creation).data).id
        }
        var upload = try await request("\(GoogleDriveConfiguration.uploadEndpoint)/\(target)", query: ["uploadType": "media"])
        upload.httpMethod = "PATCH"
        upload.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        upload.httpBody = data
        _ = try await send(upload)
    }

    // MARK: - Tải lên

    func startUpload(name: String, description: String, byteCount: Int64) async throws -> URL {
        var start = try await request(
            GoogleDriveConfiguration.uploadEndpoint, query: ["uploadType": "resumable", "fields": Self.fields]
        )
        start.httpMethod = "POST"
        start.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        start.setValue("application/octet-stream", forHTTPHeaderField: "X-Upload-Content-Type")
        start.setValue("\(byteCount)", forHTTPHeaderField: "X-Upload-Content-Length")
        start.httpBody = try JSONSerialization.data(withJSONObject: [
            "name": name, "description": description, "parents": [try await folderId()]
        ])
        start.allowsCellularAccess = !MediaBackupPreferences.isWifiOnly
        let response = try await send(start).response
        guard let location = response.value(forHTTPHeaderField: "Location"), let url = URL(string: location) else {
            throw Failure.missingSessionURL
        }
        return url
    }

    /// Hỏi Drive đã nhận tới byte nào của lượt tải dở.
    func uploadProgress(session: URL, total: Int64) async throws -> UploadStep {
        try await put(Data(), to: session, contentRange: "bytes */\(total)", fallbackOffset: 0)
    }

    func sendChunk(_ chunk: Data, to session: URL, offset: Int64, total: Int64) async throws -> UploadStep {
        let end = offset + Int64(chunk.count)
        // Drive không nói đã nhận tới đâu nghĩa là chưa nhận byte nào của khúc này.
        return try await put(chunk, to: session, contentRange: "bytes \(offset)-\(end - 1)/\(total)", fallbackOffset: 0)
    }

    private func put(_ body: Data, to session: URL, contentRange: String, fallbackOffset: Int64) async throws -> UploadStep {
        var upload = URLRequest(url: session)
        upload.httpMethod = "PUT"
        upload.setValue(contentRange, forHTTPHeaderField: "Content-Range")
        upload.timeoutInterval = 300
        upload.allowsCellularAccess = !MediaBackupPreferences.isWifiOnly
        upload.httpBody = body
        let (data, response) = try await perform(upload)
        switch response.statusCode {
        case 200, 201:
            return .completed(try JSONDecoder().decode(Entry.self, from: data))
        case 308:
            let range = response.value(forHTTPHeaderField: "Range")
            let last = range.flatMap { $0.split(separator: "-").last }.flatMap { Int64($0) }
            return .continueFrom(last.map { $0 + 1 } ?? fallbackOffset)
        case 404, 410:
            return .expired
        default:
            throw Self.failure(status: response.statusCode, body: data)
        }
    }

    // MARK: - Tải về

    func readRange(fileId: String, range: Range<Int64>) async throws -> Data {
        var download = try await request("\(GoogleDriveConfiguration.filesEndpoint)/\(fileId)", query: ["alt": "media"])
        download.setValue("bytes=\(range.lowerBound)-\(range.upperBound - 1)", forHTTPHeaderField: "Range")
        download.timeoutInterval = 300
        download.allowsCellularAccess = !MediaBackupPreferences.isWifiOnly
        let data = try await send(download).data
        guard Int64(data.count) == range.upperBound - range.lowerBound else { throw Failure.invalidResponse }
        return data
    }

    // MARK: - Hạ tầng

    private func folderId() async throws -> String {
        if let cachedFolderId { return cachedFolderId }
        let query = "mimeType='application/vnd.google-apps.folder' and name='\(Self.folderName)' and trashed=false"
        let search = try await request(
            GoogleDriveConfiguration.filesEndpoint,
            query: ["q": query, "fields": "files(id,name)", "orderBy": "createdTime", "pageSize": "10"]
        )
        let found = try JSONDecoder().decode(ListResponse.self, from: try await send(search).data).files?.first?.id
        if let found {
            cachedFolderId = found
            return found
        }
        var creation = try await request(GoogleDriveConfiguration.filesEndpoint)
        creation.httpMethod = "POST"
        creation.setValue("application/json", forHTTPHeaderField: "Content-Type")
        creation.httpBody = try JSONSerialization.data(withJSONObject: [
            "name": Self.folderName, "mimeType": "application/vnd.google-apps.folder"
        ])
        let created = try JSONDecoder().decode(GoogleDriveFile.CreateResponse.self, from: try await send(creation).data).id
        cachedFolderId = created
        return created
    }

    private func request(_ endpoint: String, query: [String: String] = [:]) async throws -> URLRequest {
        guard var components = URLComponents(string: endpoint) else { throw Failure.invalidResponse }
        if !query.isEmpty { components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
        guard let url = components.url else { throw Failure.invalidResponse }
        let token = try await GoogleDriveAuthService.shared.accessToken()
        var built = URLRequest(url: url)
        built.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        built.timeoutInterval = 60
        return built
    }

    private func send(_ request: URLRequest) async throws -> (data: Data, response: HTTPURLResponse) {
        let (data, response) = try await perform(request)
        guard (200..<300).contains(response.statusCode) else {
            throw Self.failure(status: response.statusCode, body: data)
        }
        return (data, response)
    }

    /// Lỗi mạng thoáng qua và 5xx / 429 thì thử lại; hết lượt mới báo lỗi.
    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        var attempt = 0
        while true {
            try Task.checkCancellation()
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw Failure.invalidResponse }
                let isTransient = http.statusCode == 429 || (500...599).contains(http.statusCode)
                guard isTransient, attempt < Self.maxRetries else { return (data, http) }
            } catch let error as URLError {
                if error.code == .cancelled { throw CancellationError() }
                if error.networkUnavailableReason == .cellular { throw Failure.cellularBlocked }
                guard attempt < Self.maxRetries else { throw error }
            }
            attempt += 1
            try await Task.sleep(for: .seconds(attempt * 2))
        }
    }

    private static func failure(status: Int, body: Data) -> Failure {
        let isFull = status == 403 && String(decoding: body.prefix(4096), as: UTF8.self).contains("storageQuotaExceeded")
        return isFull ? .storageFull : .http(status)
    }
}
