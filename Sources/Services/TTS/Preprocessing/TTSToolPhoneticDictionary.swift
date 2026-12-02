import Foundation

/// Từ điển phiên âm **riêng của từng trình đọc online** — Siri (`system`), Google (`google`) và mỗi TTS tiện ích (`packageId`)
/// — 1.3.1211, anh Bửu: "thêm từ điển phiên âm cho riêng mỗi tts (kiểu giống vieneutts, vtts, nghitts)", chọn khớp "mọi từ,
/// giữ dấu". Ba trình đọc offline giữ kho riêng (`TextPreprocessor`, `VieNeuJapaneseDictionary`, `VttsPhoneticDictionary`).
///
/// ## Lưu
/// **Một** file `FreeBook/TTS/phien-am-trinh-doc.plist` = `[tool: [khoá: cách đọc]]` (cùng thư mục ba từ điển kia ⇒ màn Dung
/// lượng tự đếm; sao lưu qua `BackupPaths.ttsDictionaryFiles`). Gỡ TTS tiện ích ⇒ `removeTool` bỏ nhánh của nó
/// (`TTSToolDataCleaner`). Công tắc "Áp dụng từ điển phiên âm" theo trình đọc ở `UserDefaults`
/// `ttsPhoneticDictionaryEnabled.<tool>` (thiếu = **bật** — từ điển chỉ chứa mục người dùng tự thêm).
///
/// ## Khớp
/// Như vtts: token **từ** của `TTSReplacementTokenizer` (`Kamar-Taj` là một từ), khoá NFC + chữ thường, **giữ dấu** (mục
/// "ban" không đọc thay "bàn"). Áp ở **tầng service** (`SiriTTSService`, `GoogleTTSService`, `ExtTTSService`) qua
/// `speakableText` — giọng dự phòng nhận chữ gốc. Mục người dùng thắng: cách đọc đi nguyên văn, chỉ phần còn lại mới qua
/// "Phiên âm tiếng Nhật" của trình đọc (không phiên âm hai lần).
///
/// ## Từ điển chung (1.3.1213)
/// Nhánh `commonTool` (`*`) của cùng file = **từ điển phiên âm chung** cho **mọi** trình đọc (anh Bửu: "thêm một từ điển chung
/// khi chọn lưu option tất cả thì lưu vào đó, vẫn ưu tiên từ điển riêng mỗi tts hơn"): Siri / Google / tiện ích tra ở
/// `speakableText` (riêng trước, chung sau); NghiTTS / VieNeu / vtts tra ở bước 2 của `OfflineTTSTextPipeline` — từ mà từ
/// điển riêng của trình đọc có mục thì bỏ qua từ điển chung. Công tắc `ttsPhoneticDictionaryEnabled.*` (thiếu = bật). Màn
/// quản lý ở Cài đặt › Nghe truyện (TTS).
///
/// Lớp thường + khoá (không actor): `SiriTTSService.speak` đồng bộ. Ghi file nhỏ, chỉ khi người dùng sửa.
final class TTSToolPhoneticDictionary: @unchecked Sendable {
    static let shared = TTSToolPhoneticDictionary()

    static let fileName = "phien-am-trinh-doc.plist"
    static let enabledKeyPrefix = "ttsPhoneticDictionaryEnabled."
    /// Nhánh của từ điển chung (không phải `tool` của trình đọc nào).
    static let commonTool = "*"

    private let lock = NSLock()
    private var tables: [String: [String: String]]

    private init() {
        tables = Self.loadFromDisk()
    }

    // MARK: - Công tắc

    static func enabledKey(forTool tool: String) -> String {
        enabledKeyPrefix + tool
    }

    static func isEnabled(forTool tool: String) -> Bool {
        UserDefaults.standard.object(forKey: enabledKey(forTool: tool)) as? Bool ?? true
    }

    static func setEnabled(_ enabled: Bool, forTool tool: String) {
        UserDefaults.standard.set(enabled, forKey: enabledKey(forTool: tool))
    }

    /// Trình đọc có từ điển kiểu này: Siri, Google, TTS tiện ích — ba trình đọc offline có kho riêng.
    static func supports(_ tool: String) -> Bool {
        if tool == TTSJapaneseTransliterationSettings.siriTool || tool == TTSJapaneseTransliterationSettings.googleTool {
            return true
        }
        return TTSManager.isExtensionTool(tool) && tool != TTSJapaneseTransliterationSettings.vttsTool
    }

    /// Tên hiển thị: "Siri", "Google", "chung", tên tiện ích (chưa cài / đã gỡ ⇒ `packageId`). Gọi được ở mọi thread.
    static func displayName(forTool tool: String) -> String {
        switch tool {
        case commonTool: return "chung"
        case TTSJapaneseTransliterationSettings.siriTool: return "Siri"
        case TTSJapaneseTransliterationSettings.googleTool: return "Google"
        default: return ExtensionLibraryRepository.snapshot(packageId: tool)?.name ?? tool
        }
    }

    // MARK: - Tra cứu

    /// Khoá chuẩn hoá — giống vtts: bỏ khoảng trắng hai đầu, NFC, hạ chữ thường, **không** gấp dấu.
    static func normalizedKey(_ word: String) -> String {
        VttsPhoneticDictionary.normalizedKey(word)
    }

    func all(tool: String) -> [String: String] {
        lock.lock()
        defer { lock.unlock() }
        return tables[tool] ?? [:]
    }

    func lookup(tool: String, word: String) -> String? {
        all(tool: tool)[Self.normalizedKey(word)]
    }

    /// Một mục khớp của chip gợi ý ở màn Thêm từ (1.3.1212).
    struct Hit: Sendable {
        let tool: String
        let name: String
        let badge: String
        let reading: String
    }

    /// Mọi trình đọc có mục cho `word` (theo tên), kể cả trình đọc đang tắt công tắc áp dụng — chip cho người dùng thấy mục
    /// nằm ở đâu, như chip NGI / VIE / VTT.
    func hits(for word: String) -> [Hit] {
        let key = Self.normalizedKey(word)
        guard !key.isEmpty else { return [] }
        lock.lock()
        let found = tables.compactMap { tool, words in words[key].map { (tool, $0) } }
        lock.unlock()
        return found
            .map { Hit(tool: $0.0, name: Self.displayName(forTool: $0.0), badge: Self.badge(forTool: $0.0), reading: $0.1) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Badge ngắn của chip: "SIR", "GGL", ba chữ / số đầu của tên tiện ích viết hoa (không có ⇒ "TTS").
    static func badge(forTool tool: String) -> String {
        switch tool {
        case commonTool: return "CHG"
        case TTSJapaneseTransliterationSettings.siriTool: return "SIR"
        case TTSJapaneseTransliterationSettings.googleTool: return "GGL"
        default:
            let letters = displayName(forTool: tool).filter { $0.isLetter || $0.isNumber }
            return letters.isEmpty ? "TTS" : String(letters.prefix(3)).uppercased()
        }
    }

    /// Bảng từ điển chung khi công tắc của nó bật, không thì rỗng.
    func commonEntriesIfEnabled() -> [String: String] {
        Self.isEnabled(forTool: Self.commonTool) ? all(tool: Self.commonTool) : [:]
    }

    /// Chữ đưa vào trình đọc: từ điển riêng (khi bật), rồi từ điển chung (khi bật), phần còn lại qua "Phiên âm tiếng Nhật"
    /// của trình đọc. Không mục nào khớp ⇒ y như trước 1.3.1211. Không bao giờ trả rỗng cho đầu vào khác rỗng (cách đọc lưu
    /// luôn khác rỗng).
    func speakableText(_ text: String, tool: String) -> String {
        let own = Self.isEnabled(forTool: tool) ? all(tool: tool) : [:]
        let common = commonEntriesIfEnabled()
        guard !own.isEmpty || !common.isEmpty else { return TTSJapaneseTextTransliterator.apply(text, tool: tool) }
        var result = ""
        var pending = ""
        var didMatch = false
        for token in TTSReplacementTokenizer.tokens(in: text) {
            if token.kind == .word, let reading = Self.reading(of: token.text, own: own, common: common) {
                if !pending.isEmpty {
                    result += TTSJapaneseTextTransliterator.apply(pending, tool: tool)
                    pending = ""
                }
                result += reading
                didMatch = true
            } else {
                pending += token.text
            }
        }
        guard didMatch else { return TTSJapaneseTextTransliterator.apply(text, tool: tool) }
        if !pending.isEmpty {
            result += TTSJapaneseTextTransliterator.apply(pending, tool: tool)
        }
        return result.isEmpty ? text : result
    }

    /// Riêng thắng chung.
    private static func reading(of word: String, own: [String: String], common: [String: String]) -> String? {
        let key = normalizedKey(word)
        return own[key] ?? common[key]
    }

    // MARK: - Sửa

    func update(tool: String, key: String, value: String) throws {
        let normalized = Self.normalizedKey(key)
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tool.isEmpty, !normalized.isEmpty, !trimmed.isEmpty else { return }
        try mutate { $0[tool, default: [:]][normalized] = trimmed }
    }

    func delete(tool: String, key: String) throws {
        try mutate { $0[tool]?.removeValue(forKey: Self.normalizedKey(key)) }
    }

    func deleteAll(tool: String) throws {
        try mutate { $0.removeValue(forKey: tool) }
    }

    /// Thay **cả bảng** của một trình đọc (nhập từ file). Khoá chuẩn hoá lại, mục rỗng bị bỏ.
    func replaceAll(tool: String, _ newWords: [String: String]) throws {
        var normalized: [String: String] = [:]
        for (key, value) in newWords {
            let normalizedKey = Self.normalizedKey(key)
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !normalizedKey.isEmpty, !trimmed.isEmpty else { continue }
            normalized[normalizedKey] = trimmed
        }
        try mutate { $0[tool] = normalized.isEmpty ? nil : normalized }
    }

    /// Gỡ TTS tiện ích: bỏ cả nhánh của nó (không có nhánh ⇒ không ghi file).
    func removeTool(_ tool: String) {
        lock.lock()
        let hadTable = tables[tool] != nil
        lock.unlock()
        guard hadTable else { return }
        do {
            try mutate { $0.removeValue(forKey: tool) }
        } catch {
            AppLogger.shared.log("❌ [TTSToolPhonetic] Không xoá được từ điển phiên âm của \(tool): \(error.localizedDescription)")
        }
    }

    /// Khôi phục sao lưu: gộp file của bản sao lưu vào bảng hiện có — theo từng trình đọc, mục của bản sao lưu đè mục cùng
    /// khoá (như ba từ điển kia). File không đọc được ⇒ `false`, không đổi gì.
    func mergeBackup(from url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let imported = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil))
                as? [String: [String: String]] else { return false }
        do {
            try mutate { tables in
                for (tool, words) in imported {
                    tables[tool, default: [:]].merge(words) { _, restored in restored }
                }
            }
            return true
        } catch {
            AppLogger.shared.log("❌ [TTSToolPhonetic] Khôi phục từ điển phiên âm lỗi: \(error.localizedDescription)")
            return false
        }
    }

    /// Đọc lại từ đĩa — sau khi khôi phục bản sao lưu ghi đè file.
    func loadResources() {
        let loaded = Self.loadFromDisk()
        lock.lock()
        tables = loaded
        lock.unlock()
    }

    // MARK: - Đĩa

    static func fileURL() -> URL? {
        (try? ModelStore())?.rootURL.appendingPathComponent(fileName)
    }

    private static func loadFromDisk() -> [String: [String: String]] {
        guard let url = fileURL(), let data = try? Data(contentsOf: url) else { return [:] }
        return ((try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: [String: String]]) ?? [:]
    }

    /// Sửa bảng rồi ghi cả file dưới khoá; ghi lỗi ⇒ bảng trong RAM về như cũ.
    private func mutate(_ change: (inout [String: [String: String]]) -> Void) throws {
        lock.lock()
        defer { lock.unlock() }
        var updated = tables
        change(&updated)
        updated = updated.filter { !$0.value.isEmpty }
        guard let url = Self.fileURL() else {
            throw NSError(
                domain: "TTSToolPhoneticDictionary",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Không định vị được thư mục FreeBook/TTS."]
            )
        }
        let data = try PropertyListSerialization.data(fromPropertyList: updated, format: .xml, options: 0)
        try data.write(to: url, options: .atomic)
        tables = updated
        AppLogger.shared.log("🗣️ [TTSToolPhonetic] Lưu \(updated.values.reduce(0) { $0 + $1.count }) mục / \(updated.count) trình đọc")
    }
}
