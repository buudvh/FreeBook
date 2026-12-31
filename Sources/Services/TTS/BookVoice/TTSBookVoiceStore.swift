import Foundation

/// **Giọng riêng cho từng truyện** (2026-12-15, plan mục 16 — anh Bửu chọn công tắc theo truyện): bản riêng = trình đọc +
/// giọng + tốc độ của một `bookId`. Logic bật / áp / trả ở `TTSManager+BookVoice`; đây chỉ là chỗ lưu.
///
/// ## Cách áp: tạm ghi đè khoá chung
/// Cài đặt trình đọc nằm rải trong `UserDefaults` (`ttsTool`, `ttsRate`, mỗi trình đọc một khoá tốc độ + giọng) và nhiều chỗ
/// đọc thẳng khoá chung (`VieNeuHybridRouting`, `VieNeuModelChoice.current`, `storedVttsVoice`, `@AppStorage("ttsTool")`…).
/// Nên lúc nghe truyện có bản riêng, app **sao khoá chung ra một bản dự phòng rồi ghi giá trị của truyện vào khoá chung**;
/// rời truyện thì chép giá trị đang dùng ngược vào bản riêng (bắt cả chỗ ghi khoá không qua `TTSManager`) rồi trả khoá chung
/// từ bản dự phòng. Bất biến: **có bản dự phòng ⇔ có truyện đang áp** (`appliedBookId`); chỉ `beginOverride` lúc chưa áp mới
/// ghi bản dự phòng — áp lại cùng truyện không được sao lần hai (sao lần hai là lưu giá trị của truyện làm "chung").
///
/// Sao **lười theo trình đọc**: lúc áp chỉ sao khoá nền + khoá của trình đọc trong bản riêng; đổi sang trình đọc khác lúc đang
/// áp thì sao thêm khoá của trình đọc đó (`backUpKeysIfNeeded`, gọi trước khi `TTSManager` nạp tham số của nó). Khoá của trình
/// đọc không đụng tới (vd giọng NghiTTS chọn ở màn Giọng dự phòng của TTS tiện ích) không bị trả lại ⇒ không mất thay đổi chung.
/// Danh sách tên khoá đã sao lưu riêng: khoá vắng lúc sao (dùng mặc định) ⇒ trả lại bằng cách xoá.
///
/// App chết lúc đang áp ⇒ `recoverStaleOverride()` ở đầu `TTSManager.init` (trước mọi chỗ đọc `ttsTool`) làm y như rời truyện.
///
/// Sao lưu cài đặt (`BackupSettingsArchiver`): ba khoá trạng thái áp (`transientKeys`) không đi vào bản sao lưu; sao lưu lúc
/// đang áp thì khoá chung lấy từ bản dự phòng (`globalBackup()`), không lấy giá trị của truyện; khôi phục thì rời truyện
/// trước (`endOverride`) để khoá vừa khôi phục là cài đặt chung.
///
/// Bản riêng (`profilesKey`) chữ không dấu chấm ⇒ `BackupSettingsArchiver` tự gói. Đổi nguồn chép theo (`BookSourceMigrator.copyBookScopedSettings`:
/// truyện đích đã có bản riêng thì giữ), xoá truyện thì xoá (`removeBookScopedSettings`, `BookStorageManager.deleteBookSideData`).
final class TTSBookVoiceStore: @unchecked Sendable {
    static let shared = TTSBookVoiceStore()

    struct Profile: Equatable, Sendable {
        /// `TTSManager.tool`: `system` / `nghitts` / `vieneu` / `vtts` / `packageId` của TTS tiện ích.
        let tool: String
        /// Giọng của trình đọc; VieNeu = `VieNeuVoiceSelection.storageValue` ("nano:<tên>" / "turbo:<id>" — giọng kèm model).
        let voice: String
        let speed: Double
    }

    /// `[bookId: ["tool": String, "voice": String, "speed": Double]]`.
    static let profilesKey = "ttsBookVoiceProfiles"
    /// `bookId` đang áp (khoá chung đang mang giá trị của truyện này).
    static let appliedBookKey = "ttsBookVoiceAppliedBook"
    /// `[tên khoá: giá trị]` của khoá chung **có mặt** lúc sao.
    static let backupValuesKey = "ttsBookVoiceGlobalBackup"
    /// Mọi tên khoá đã sao (kể cả khoá vắng).
    static let backupNamesKey = "ttsBookVoiceGlobalBackupKeys"

    /// Khoá nền luôn sao: trình đọc, tốc độ chung (mặc định của trình đọc chưa có khoá riêng), bản sao cấu hình tiện ích.
    static let baseKeys = ["ttsTool", "ttsRate", "ttsExtensionConfigJson"]

    /// Trạng thái áp của máy này — không sao lưu (`BackupSettingsArchiver.deniedKeys`).
    static let transientKeys: Set<String> = [appliedBookKey, backupValuesKey, backupNamesKey]

    /// Đọc-sửa-ghi các từ điển `UserDefaults` ⇒ tuần tự hoá (đổi nguồn / xoá truyện chạy ngoài main).
    private let lock = NSLock()

    private init() {}

    // MARK: - Khoá theo trình đọc

    /// Khoá tốc độ của trình đọc — trùng `TTSManager.persistSpeed` (`VttsSettings.rateKey` = "vttsRate"; enum đó lồng trong
    /// type `@MainActor` nên không đọc từ đây).
    static func rateKey(forTool tool: String) -> String {
        switch tool {
        case "system": return "systemRate"
        case "nghitts": return "nghittsRate"
        case "vieneu": return "vieneuRate"
        case "vtts": return "vttsRate"
        case "vipocket": return "vipocketRate"
        case "viettiny": return "viettinyRate"
        case "donglao": return "donglaoRate"
        default: return "extRate_\(tool)"
        }
    }

    /// Khoá giọng của trình đọc — trùng `TTSManager.persistVoice`. VieNeu lưu qua `VieNeuVoiceSelection` (hai khoá).
    static func voiceKeys(forTool tool: String) -> [String] {
        switch tool {
        case "system": return ["systemVoice"]
        case "nghitts": return ["nghittsVoice"]
        case "vieneu": return [VieNeuVoiceSelection.defaultsKey, VieNeuVoiceSelection.lastNanoVoiceKey]
        case "vtts": return ["vttsVoice"]
        case "vipocket": return ["vipocketVoice"]
        case "viettiny": return ["viettinyVoice"]
        case "donglao": return ["donglaoVoice"]
        default: return ["extVoice_\(tool)"]
        }
    }

    static func keys(forTool tool: String) -> [String] {
        [rateKey(forTool: tool)] + voiceKeys(forTool: tool)
    }

    // MARK: - Bản riêng theo truyện

    func profile(bookId: String) -> Profile? {
        guard !bookId.isEmpty,
              let raw = UserDefaults.standard.dictionary(forKey: Self.profilesKey)?[bookId] as? [String: Any],
              let tool = raw["tool"] as? String, !tool.isEmpty else { return nil }
        let speed = (raw["speed"] as? Double) ?? (raw["speed"] as? NSNumber)?.doubleValue ?? 1
        return Profile(tool: tool, voice: (raw["voice"] as? String) ?? "", speed: speed > 0 ? speed : 1)
    }

    func hasProfile(bookId: String) -> Bool {
        profile(bookId: bookId) != nil
    }

    func setProfile(_ profile: Profile, bookId: String) {
        guard !bookId.isEmpty else { return }
        updateProfiles { $0[bookId] = ["tool": profile.tool, "voice": profile.voice, "speed": profile.speed] as [String: Any] }
    }

    /// Chép bản riêng của truyện cũ sang truyện đích nếu đích chưa có. Không xoá gì.
    func copy(from oldBookId: String, to newBookId: String) {
        guard !oldBookId.isEmpty, !newBookId.isEmpty, oldBookId != newBookId else { return }
        updateProfiles { table in
            guard table[newBookId] == nil, let value = table[oldBookId] else { return }
            table[newBookId] = value
        }
    }

    func remove(bookId: String) {
        guard !bookId.isEmpty else { return }
        updateProfiles { $0[bookId] = nil }
    }

    /// Giọng VieNeu nhân bản vừa đổi tên / bị xoá (`VieNeuCustomVoiceActions`) ⇒ bản riêng và bản dự phòng khoá chung còn trỏ
    /// giọng cũ chuyển sang `new`. Không thì nghe truyện có bản riêng ghi lại giọng không còn vào khoá chung (engine Nano tra
    /// giọng theo **tên**), hoặc rời truyện trả tên cũ về khoá chung. Khoá chung đang dùng do `VieNeuCustomVoiceActions` tự sửa.
    func retargetVieNeuVoice(from old: VieNeuVoiceSelection, to new: VieNeuVoiceSelection) {
        let oldValue = old.storageValue
        let newValue = new.storageValue
        guard oldValue != newValue else { return }
        var books: [String] = []
        updateProfiles { table in
            for (bookId, raw) in table {
                guard var entry = raw as? [String: Any], entry["tool"] as? String == "vieneu",
                      entry["voice"] as? String == oldValue else { continue }
                entry["voice"] = newValue
                table[bookId] = entry
                books.append(bookId)
            }
        }
        var backupChanged = false
        lock.lock()
        let defaults = UserDefaults.standard
        if defaults.string(forKey: Self.appliedBookKey)?.isEmpty == false,
           var values = defaults.dictionary(forKey: Self.backupValuesKey) {
            if values[VieNeuVoiceSelection.defaultsKey] as? String == oldValue {
                values[VieNeuVoiceSelection.defaultsKey] = newValue
                backupChanged = true
            }
            if old.model == .nano, new.model == .nano, !new.voiceId.isEmpty,
               values[VieNeuVoiceSelection.lastNanoVoiceKey] as? String == old.voiceId {
                values[VieNeuVoiceSelection.lastNanoVoiceKey] = new.voiceId
                backupChanged = true
            }
            if backupChanged { defaults.set(values, forKey: Self.backupValuesKey) }
        }
        lock.unlock()
        guard !books.isEmpty || backupChanged else { return }
        AppLogger.shared.log(
            "🎙️ [TTSBookVoice] Giọng VieNeu \(oldValue) → \(newValue): sửa \(books.count) bản riêng"
                + (backupChanged ? " + bản dự phòng khoá chung" : "")
        )
    }

    private func updateProfiles(_ change: (inout [String: Any]) -> Void) {
        lock.lock()
        defer { lock.unlock() }
        var table = UserDefaults.standard.dictionary(forKey: Self.profilesKey) ?? [:]
        let before = table.count
        change(&table)
        if table.isEmpty {
            if before > 0 { UserDefaults.standard.removeObject(forKey: Self.profilesKey) }
            return
        }
        UserDefaults.standard.set(table, forKey: Self.profilesKey)
    }

    // MARK: - Ghi đè khoá chung

    var appliedBookId: String? {
        UserDefaults.standard.string(forKey: Self.appliedBookKey).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Giá trị **đang dùng** đọc từ khoá chung (trình đọc + giọng + tốc độ của trình đọc đó).
    static func liveProfile() -> Profile {
        let defaults = UserDefaults.standard
        let tool = defaults.string(forKey: "ttsTool").flatMap { $0.isEmpty ? nil : $0 } ?? "vtts" // = mặc định của `TTSManager.init`
        let ownRate = defaults.double(forKey: rateKey(forTool: tool))
        let commonRate = defaults.double(forKey: "ttsRate")
        let speed = ownRate > 0 ? ownRate : (commonRate > 0 ? commonRate : 1)
        let voice: String
        if tool == "vieneu" {
            voice = VieNeuVoiceSelection.stored.storageValue
        } else {
            voice = voiceKeys(forTool: tool).first.flatMap { defaults.string(forKey: $0) } ?? ""
        }
        return Profile(tool: tool, voice: voice, speed: speed)
    }

    /// Ghi bản riêng vào khoá chung (sau `beginOverride`). Giọng rỗng ⇒ xoá khoá giọng để trình đọc dùng giọng mặc định.
    static func writeGlobal(_ profile: Profile) {
        let defaults = UserDefaults.standard
        defaults.set(profile.tool, forKey: "ttsTool")
        defaults.set(profile.speed, forKey: "ttsRate")
        defaults.set(profile.speed, forKey: rateKey(forTool: profile.tool))
        if profile.tool == "vieneu" {
            if let selection = VieNeuVoiceSelection(storageValue: profile.voice) {
                VieNeuVoiceSelection.store(selection)
            }
        } else if let key = voiceKeys(forTool: profile.tool).first {
            if profile.voice.isEmpty {
                defaults.removeObject(forKey: key)
            } else {
                defaults.set(profile.voice, forKey: key)
            }
        }
    }

    /// Bắt đầu áp truyện `bookId`: sao khoá nền + khoá của `tool` rồi ghi dấu đang áp. Đã có truyện đang áp ⇒ chỉ dời dấu
    /// (không sao lần hai).
    func beginOverride(bookId: String, tool: String) {
        guard !bookId.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        let defaults = UserDefaults.standard
        if defaults.string(forKey: Self.appliedBookKey)?.isEmpty == false {
            defaults.set(bookId, forKey: Self.appliedBookKey)
            return
        }
        defaults.removeObject(forKey: Self.backupValuesKey)
        defaults.removeObject(forKey: Self.backupNamesKey)
        appendBackupLocked(names: Self.baseKeys + Self.keys(forTool: tool))
        defaults.set(bookId, forKey: Self.appliedBookKey)
    }

    /// Đang áp mà trình đọc đổi sang `tool` ⇒ sao thêm khoá của nó (gọi **trước** khi `TTSManager` nạp tham số trình đọc mới).
    func backUpKeysIfNeeded(forTool tool: String) {
        lock.lock()
        defer { lock.unlock() }
        guard UserDefaults.standard.string(forKey: Self.appliedBookKey)?.isEmpty == false else { return }
        appendBackupLocked(names: Self.keys(forTool: tool))
    }

    /// Đổi nguồn lúc đang áp: dấu đang áp sang truyện mới (bản dự phòng giữ nguyên).
    func moveOverride(to bookId: String) {
        guard !bookId.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        guard UserDefaults.standard.string(forKey: Self.appliedBookKey)?.isEmpty == false else { return }
        UserDefaults.standard.set(bookId, forKey: Self.appliedBookKey)
    }

    /// Rời truyện đang áp: bản riêng còn ⇒ chép giá trị đang dùng vào nó; trả khoá chung từ bản dự phòng; xoá dấu.
    /// Bản riêng đã xoá (tắt công tắc, xoá truyện) ⇒ chỉ trả khoá, không tạo lại bản riêng. `nil` ⇒ không có gì để rời.
    @discardableResult
    func endOverride() -> String? {
        guard let bookId = appliedBookId else { return nil }
        if hasProfile(bookId: bookId) {
            setProfile(Self.liveProfile(), bookId: bookId)
        }
        lock.lock()
        defer { lock.unlock() }
        let defaults = UserDefaults.standard
        let values = defaults.dictionary(forKey: Self.backupValuesKey) ?? [:]
        for name in defaults.stringArray(forKey: Self.backupNamesKey) ?? [] {
            if let value = values[name] {
                defaults.set(value, forKey: name)
            } else {
                defaults.removeObject(forKey: name)
            }
        }
        defaults.removeObject(forKey: Self.backupValuesKey)
        defaults.removeObject(forKey: Self.backupNamesKey)
        defaults.removeObject(forKey: Self.appliedBookKey)
        return bookId
    }

    /// Bản dự phòng khoá chung khi đang áp (`nil` ⇒ không áp): `names` = mọi khoá đã sao, `values` = khoá có mặt lúc sao.
    func globalBackup() -> (names: [String], values: [String: Any])? {
        lock.lock()
        defer { lock.unlock() }
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: Self.appliedBookKey)?.isEmpty == false else { return nil }
        return (defaults.stringArray(forKey: Self.backupNamesKey) ?? [], defaults.dictionary(forKey: Self.backupValuesKey) ?? [:])
    }

    /// Đầu `TTSManager.init`: lần trước app chết lúc đang áp ⇒ rời truyện như thường (khoá chung về như cũ trước khi đọc).
    func recoverStaleOverride() {
        guard let bookId = endOverride() else { return }
        AppLogger.shared.log("🎙️ [TTSBookVoice] Mở app còn dấu đang áp giọng riêng (bookId=\(bookId)) ⇒ trả cài đặt chung")
    }

    /// Thêm tên khoá chưa sao vào bản dự phòng cùng giá trị hiện tại (vắng thì chỉ ghi tên). Gọi khi đang giữ `lock`.
    private func appendBackupLocked(names: [String]) {
        let defaults = UserDefaults.standard
        var saved = defaults.stringArray(forKey: Self.backupNamesKey) ?? []
        var values = defaults.dictionary(forKey: Self.backupValuesKey) ?? [:]
        var changed = false
        for name in names where !saved.contains(name) {
            saved.append(name)
            if let value = defaults.object(forKey: name) { values[name] = value }
            changed = true
        }
        guard changed else { return }
        defaults.set(saved, forKey: Self.backupNamesKey)
        defaults.set(values, forKey: Self.backupValuesKey)
    }
}
