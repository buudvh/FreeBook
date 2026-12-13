import Foundation

/// Cài đặt của trình đọc **"Siri giọng hay (Phím tắt)"** (2026-12-13, anh Bửu duyệt thiết kế: "Gắn luôn", "Chỉ kiểu B").
///
/// `AVSpeechSynthesizer` (trình đọc Siri `system`) không có giọng Siri — chỉ app Phím tắt có, qua hành động "Tạo âm thanh
/// nói từ văn bản" (*Make Spoken Audio from Text*). Nên app mở một máy chủ HTTP nhỏ trên `127.0.0.1`
/// (`SiriShortcutHTTPServer`); một phím tắt chạy ngầm lặp lại: hỏi app đoạn cần đọc (`GET /siri/next`) → tạo file tiếng
/// bằng giọng Siri → gửi file về (`POST /siri/audio`). App phát file đó qua **đường phát của TTS tiện ích** (remote) nên
/// giữ được tô đoạn, tạm dừng, tua, tốc độ, màn khoá, nạp trước, hẹn giờ, sang chương, giọng dự phòng.
///
/// Mọi thành viên `nonisolated` (enum không thuộc actor nào): `TTSChapterPrefetcher` / `TTSNextChapterPrefixSynthesizer`
/// gọi định tuyến ngoài `MainActor`.
enum SiriShortcutTTSSettings {
    /// `TTSManager.tool` của trình đọc. **Không** phải TTS tiện ích (`TTSManager.isExtensionTool` loại nó) nhưng đi đường
    /// remote (`TTSManager.isRemoteEngine`).
    static let tool = "siriShortcut"

    /// Từ điển phiên âm + "Phiên âm tiếng Nhật" dùng **chung của Siri** (anh Bửu duyệt) — mọi chỗ đọc cài đặt phát âm theo
    /// tool phải đổi tool này về `system` qua `pronunciationTool(for:)`.
    static let pronunciationTool = TTSJapaneseTransliterationSettings.siriTool

    /// `selectedVoice` cố định: giọng chọn trong phím tắt, app không biết. Không để rỗng — `TTSManager.setupEngines` gán
    /// giọng NghiTTS mặc định cho `selectedVoice` rỗng.
    static let voiceId = "shortcut"

    static let portKey = "siriShortcutPort"
    static let tokenKey = "siriShortcutToken"
    static let shortcutNameKey = "siriShortcutName"
    static let rateKey = "siriShortcutRate"
    static let chunkKey = "siriShortcutChunk"

    /// Cổng mặc định — **dưới** 49152: iOS cấp cổng tạm (máy chủ phim offline `port: .any`, relay DNS) trong 49152–65535.
    static let defaultPort: UInt16 = 41873
    static let portRange: ClosedRange<Int> = 1024...49151
    static let defaultShortcutName = "Tàng Công Các Siri"
    /// Độ dài đoạn mặc định: mỗi lượt tốn một vòng hỏi + một lần tạo tiếng ⇒ đoạn dài hơn Siri thường (200).
    static let defaultChunkLength = 300
    /// Số đoạn nạp trước cố định (không có hàng chỉnh — `TTSBufferSettingRows.kinds` chỉ có độ dài đoạn).
    static let prefetchCount = 3
    static let prefetchDelayMs = 300

    /// Long-poll của `GET /siri/next`: không có việc thì giữ kết nối tối đa ngần này rồi trả rỗng.
    static let longPollSeconds: TimeInterval = 20

    static func pronunciationTool(for tool: String) -> String {
        tool == Self.tool ? pronunciationTool : tool
    }

    static var port: UInt16 {
        get {
            let saved = UserDefaults.standard.integer(forKey: portKey)
            return portRange.contains(saved) ? UInt16(saved) : defaultPort
        }
        set { UserDefaults.standard.set(Int(newValue), forKey: portKey) }
    }

    /// Mã bí mật sinh **một lần** rồi lưu — app khác trên máy cũng thấy `127.0.0.1`, sai mã ⇒ 403.
    static var token: String {
        if let saved = UserDefaults.standard.string(forKey: tokenKey), !saved.isEmpty { return saved }
        let fresh = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(16)
        UserDefaults.standard.set(String(fresh), forKey: tokenKey)
        return String(fresh)
    }

    static var shortcutName: String {
        get {
            let saved = UserDefaults.standard.string(forKey: shortcutNameKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (saved?.isEmpty ?? true) ? defaultShortcutName : saved!
        }
        set { UserDefaults.standard.set(newValue, forKey: shortcutNameKey) }
    }

    static var baseURL: String { "http://127.0.0.1:\(port)" }
    /// URL hành động "Lấy nội dung URL" thứ nhất của phím tắt (hỏi việc).
    static var nextURL: String { "\(baseURL)/siri/next?token=\(token)" }
    /// URL gửi tiếng — phím tắt nối thêm `&id=` + giá trị `id` vừa nhận.
    static var audioURLPrefix: String { "\(baseURL)/siri/audio?token=\(token)&id=" }

    /// `shortcuts://run-shortcut?name=…` — mở app Phím tắt chạy phím tắt theo tên.
    static var runShortcutURL: URL? { shortcutsURL(action: "run-shortcut") }

    /// `shortcuts://open-shortcut?name=…` — mở phím tắt trong trình sửa (đổi giọng ở hành động tạo tiếng).
    static var openShortcutURL: URL? { shortcutsURL(action: "open-shortcut") }

    private static func shortcutsURL(action: String) -> URL? {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+?")
        let encoded = shortcutName.addingPercentEncoding(withAllowedCharacters: allowed) ?? shortcutName
        return URL(string: "shortcuts://\(action)?name=\(encoded)")
    }
}
