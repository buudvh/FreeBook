import Foundation

/// Từ điển phiên âm **riêng của DongLao** (khoá = từ gốc, giá trị = cách đọc tiếng Việt) — cùng khuôn
/// `VttsPhoneticDictionary`: độc lập với từ điển NghiTTS / VieNeu / vtts, sửa bên này không đổi cách đọc
/// bên kia. Checklist trình đọc offline mới (`.claude/rules/tts.md`) đòi mỗi trình đọc một kho riêng.
///
/// Khoá hạ chữ thường, **giữ dấu**, NFC: pipeline tra **mọi** token của đoạn (profile `.allWords`) kể cả
/// chữ Việt có dấu, gấp dấu thì mục "ban" thay luôn "bàn", "bán". Cách đọc được pipeline chuẩn hoá cho phoneme DongLao (chữ số đọc tiếng Việt, gạch nối âm tiết thành khoảng trắng, gấp macron) rồi SeaG2P phonemize như chữ thường.
///
/// File `FreeBook/TTS/phien-am-donglao.plist` (cùng thư mục các từ điển kia ⇒ màn Dung lượng tự đếm).
/// Màn sửa `DongLaoPhoneticDictionaryView` (khuôn vtts), đích lưu "DongLao" ở sheet thêm từ, chip gợi
/// ý badge DLA; từ điển chung "Tất cả trình đọc" vẫn áp, riêng thắng chung.
actor DongLaoPhoneticDictionary {
    static let shared = DongLaoPhoneticDictionary()

    static let fileName = "phien-am-donglao.plist"
    /// Công tắc "Áp dụng từ điển phiên âm DongLao" — chưa có khoá ⇒ **bật** (từ điển chỉ chứa mục người dùng tự thêm).
    static let enabledKey = "donglaoDictionaryEnabled"

    private var words: [String: String] = [:]

    private init() {
        words = Self.loadFromDisk()
    }

    /// Đọc `UserDefaults` thuần — gọi được ở mọi thread.
    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    // MARK: - Tra cứu

    /// Khoá chuẩn hoá giống đường tra lúc đọc: bỏ khoảng trắng hai đầu, NFC, hạ chữ thường. **Không** gấp dấu.
    static func normalizedKey(_ word: String) -> String {
        word
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .precomposedStringWithCanonicalMapping
            .lowercased()
    }

    func lookup(_ word: String) -> String? {
        words[Self.normalizedKey(word)]
    }

    /// Cả bảng — tầng gọi tra nhiều token mà chỉ tốn một lượt nhảy actor.
    func all() -> [String: String] {
        words
    }

    // MARK: - Sửa

    func update(key: String, value: String) throws {
        let normalized = Self.normalizedKey(key)
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty, !trimmed.isEmpty else { return }
        words[normalized] = trimmed
        try saveToDisk()
    }

    func delete(key: String) throws {
        words.removeValue(forKey: Self.normalizedKey(key))
        try saveToDisk()
    }

    func deleteAll() throws {
        words.removeAll()
        try saveToDisk()
    }

    /// Thay **cả bảng** rồi ghi một lần (nhập từ file). Khoá được chuẩn hoá lại, mục rỗng bị bỏ.
    func replaceAll(_ newWords: [String: String]) throws {
        var normalized: [String: String] = [:]
        for (key, value) in newWords {
            let normalizedKey = Self.normalizedKey(key)
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !normalizedKey.isEmpty, !trimmed.isEmpty else { continue }
            normalized[normalizedKey] = trimmed
        }
        words = normalized
        try saveToDisk()
    }

    /// Đọc lại từ đĩa — sau khi khôi phục bản sao lưu ghi đè file.
    func loadResources() {
        words = Self.loadFromDisk()
    }

    // MARK: - Đĩa

    static func fileURL() -> URL? {
        (try? ModelStore())?.rootURL.appendingPathComponent(fileName)
    }

    private static func loadFromDisk() -> [String: String] {
        guard let url = fileURL(), let data = try? Data(contentsOf: url) else { return [:] }
        return ((try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: String]) ?? [:]
    }

    private func saveToDisk() throws {
        guard let url = Self.fileURL() else {
            throw NSError(
                domain: "DongLaoPhoneticDictionary",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Không định vị được thư mục FreeBook/TTS."]
            )
        }
        let data = try PropertyListSerialization.data(fromPropertyList: words, format: .xml, options: 0)
        try data.write(to: url, options: .atomic)
        AppLogger.shared.log("🗣️ [DongLaoPhoneticDictionary] Lưu \(words.count) mục vào \(url.lastPathComponent)")
    }
}
