import Foundation
import JavaScriptCore

/// Bộ phiên âm **VietTiny**: bản JS gốc `web/g2p.js` của VietTiny-TTS v0.6.1 (Apache-2.0,
/// đóng trong bundle ở `Sources/Resources/VietTinyG2P.js`, chỉ bỏ `export` + thêm shim)
/// chạy bằng **JavaScriptCore** — không port Swift, để luật số/ngày/đơn vị/tiền/Anh khớp
/// từng ký tự với bản gốc (golden 17 câu kiểm bằng node: 15/17 khớp không cần letters,
/// 2 câu còn lại lệch đúng ở từ OOV mà `letters.onnx` lấp).
///
/// Luồng một lượt đọc (khuôn `learn()` + `styled()` của bản gốc, tách qua shim vì
/// JavaScriptCore không chờ được async ORT): `candidates(text)` trả các từ ngoài từ điển
/// mà `learn()` sẽ hỏi `letters.onnx` → engine chạy model, `setLearned(key:sounds:)` ghi
/// vào bảng `learned` của JS → `styled(text)` trả `[[phonemes, englishStyle], …]` theo câu.
///
/// `JSContext` không an toàn đa luồng: mọi lời gọi đi qua `lock` của `VietTinyEngine`
/// (mỗi lúc một lượt tổng hợp, như session ORT). Lexicon nạp một lần lúc `prepare()`:
/// `lexicon.txt.gz` (~0,82 MB) giải gzip bằng `LegadoInflate` sẵn có của repo
/// (Compression framework, header gzip RFC 1952) rồi truyền text (~2,8 MB) vào JS.
final class VietTinyG2P {
    enum Failure: LocalizedError {
        case scriptMissing
        case lexiconUnreadable
        case scriptError(String)

        var errorDescription: String? {
            switch self {
            case .scriptMissing:
                return "Thiếu VietTinyG2P.js trong bundle."
            case .lexiconUnreadable:
                return "Không giải nén được lexicon VietTiny — tải lại model."
            case .scriptError(let message):
                return "Bộ phiên âm VietTiny lỗi: \(message)"
            }
        }
    }

    /// Một từ ngoài từ điển cần `letters.onnx`: `word` là dạng đưa vào model
    /// (plainLetters của bản gốc), `key` là khoá lưu vào bảng learned.
    struct Candidate {
        let word: String
        let key: String
    }

    /// Một câu đã phiên âm: chuỗi phoneme + có lấy nhịp tiếng Anh không.
    struct Sentence {
        let phonemes: String
        let englishStyle: Bool
    }

    /// Bảng âm của letters model (section 3 của lexicon, 61 ký tự) — tách theo
    /// **unicode scalar** như `[...sounds]` của JS (dấu tổ hợp đứng riêng), không theo
    /// grapheme cluster của Swift `Character`.
    let sounds: [String]

    private let context: JSContext
    private let shim: JSValue
    private var lastException: String?

    init(lexiconText: String) throws {
        guard let scriptURL = Bundle.main.url(forResource: "VietTinyG2P", withExtension: "js"),
              let script = try? String(contentsOf: scriptURL, encoding: .utf8) else {
            throw Failure.scriptMissing
        }
        guard let context = JSContext() else {
            throw Failure.scriptError("không tạo được JSContext")
        }
        self.context = context
        var exception: String?
        context.exceptionHandler = { _, value in
            exception = value?.toString() ?? "lỗi JavaScript không rõ"
        }
        context.evaluateScript(script)
        if let exception { throw Failure.scriptError(exception) }
        guard let shim = context.objectForKeyedSubscript("__viettiny"),
              !shim.isUndefined else {
            throw Failure.scriptError("thiếu shim __viettiny")
        }
        self.shim = shim
        // exceptionHandler giữ tham chiếu yếu tới self qua closure dưới đây; lượt create
        // dùng biến cục bộ `exception` ở trên.
        let soundsJSON = shim.invokeMethod("create", withArguments: [lexiconText])?.toString()
        if let exception { throw Failure.scriptError(exception) }
        guard let soundsJSON,
              let data = soundsJSON.data(using: .utf8),
              let soundsText = try? JSONDecoder().decode(String.self, from: data) else {
            throw Failure.scriptError("create() không trả bảng sounds")
        }
        sounds = soundsText.unicodeScalars.map { String($0) }
        context.exceptionHandler = { [weak self] _, value in
            self?.lastException = value?.toString() ?? "lỗi JavaScript không rõ"
        }
    }

    /// Nạp lexicon từ gói đã tải: đọc `lexicon.txt.gz`, giải gzip, dựng G2P.
    static func load() throws -> VietTinyG2P {
        let url = try VietTinyModelStore.fileURL("lexicon.txt.gz")
        guard let compressed = try? Data(contentsOf: url),
              let outcome = try? LegadoInflate.inflate(compressed, format: .gzip),
              let text = String(data: outcome.output, encoding: .utf8) else {
            throw Failure.lexiconUnreadable
        }
        return try VietTinyG2P(lexiconText: text)
    }

    /// Các từ `learn()` của bản gốc sẽ hỏi letters model, theo đúng thứ tự xuất hiện,
    /// đã khử trùng theo `key`.
    func candidates(text: String) throws -> [Candidate] {
        let json = try call("candidates", arguments: [text])
        guard let data = json.data(using: .utf8),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw Failure.scriptError("candidates() trả JSON hỏng")
        }
        return rows.compactMap { row in
            guard let word = row["word"] as? String, let key = row["key"] as? String else {
                return nil
            }
            return Candidate(word: word, key: key)
        }
    }

    /// Ghi kết quả letters model vào bảng learned của JS (bản gốc: `learned.set(key, [out])`,
    /// chỉ khi `out` không rỗng).
    func setLearned(key: String, sounds: String) throws {
        _ = try call("setLearned", arguments: [key, sounds])
    }

    /// Phiên âm theo câu: `[[phonemes, englishStyle], …]`, đã bỏ câu không có âm đọc.
    func styled(text: String) throws -> [Sentence] {
        let json = try call("styled", arguments: [text])
        guard let data = json.data(using: .utf8),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[Any]] else {
            throw Failure.scriptError("styled() trả JSON hỏng")
        }
        return rows.compactMap { row in
            guard row.count == 2, let phonemes = row[0] as? String,
                  let english = row[1] as? Bool else { return nil }
            return Sentence(phonemes: phonemes, englishStyle: english)
        }
    }

    private func call(_ method: String, arguments: [Any]) throws -> String {
        lastException = nil
        let result = shim.invokeMethod(method, withArguments: arguments)
        if let lastException { throw Failure.scriptError(lastException) }
        guard let result, !result.isUndefined, !result.isNull else {
            throw Failure.scriptError("\(method)() không trả kết quả")
        }
        return result.toString() ?? ""
    }
}
