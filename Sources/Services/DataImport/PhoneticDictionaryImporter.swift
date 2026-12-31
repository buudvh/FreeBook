import Foundation

/// Nhập file vào sáu **từ điển phiên âm** (NghiTTS, VieNeu-TTS, vtts — 1.3.1041, ViPocket, VietTiny, DongLao) theo ba `DataImportMode` (popup chọn cách
/// nhập).
///
/// Đặt ngoài `Services/TTS/` có chủ ý: chỉ gọi API công khai của hai kho (`TextPreprocessor.replaceAllWords`,
/// `VieNeuJapaneseDictionary.replaceAll`) — gộp xong trên RAM rồi ghi **một lần**, không đổi gì trong kho.
///
/// Khoá so trùng = khoá **đúng như kho tra lúc đọc**:
/// - NghiTTS: `PhoneticDictionaryKey.normalized` (như `TextPreprocessor.updateWord` — giữ dấu tiếng Việt từ 1.3.1211). Đường
///   nhập cũ ghi khoá .plist / .json nguyên văn ⇒ khoá có chữ hoa là mục chết và "Gộp" sẽ tạo mục trùng.
/// - VieNeu: `VieNeuJapaneseDictionary.normalizedKey` (cùng hàm, giữ dấu tiếng Việt); mục khoá / cách đọc rỗng bị bỏ.
/// - vtts: `VttsPhoneticDictionary.normalizedKey` (hạ chữ thường, **giữ dấu**); mục rỗng bị bỏ.
/// - ViPocket: `ViPocketPhoneticDictionary.normalizedKey` (hạ chữ thường, **giữ dấu**); mục rỗng bị bỏ.
/// - VietTiny: `VietTinyPhoneticDictionary.normalizedKey` (hạ chữ thường, **giữ dấu**); mục rỗng bị bỏ.
/// - DongLao: `DongLaoPhoneticDictionary.normalizedKey` (hạ chữ thường, **giữ dấu**); mục rỗng bị bỏ.
enum PhoneticDictionaryImporter {
    enum Failure: LocalizedError {
        case empty

        var errorDescription: String? {
            switch self {
            case .empty: return "File không có mục từ điển hợp lệ nào."
            }
        }
    }

    /// Nhập vào từ điển NghiTTS. `fileWords` là bảng vừa đọc từ file (chưa chuẩn hoá khoá).
    static func importNghiTTS(_ fileWords: [String: String], mode: DataImportMode) async throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = PhoneticDictionaryKey.normalized(rawKey)
            guard !key.isEmpty else { continue }
            incoming[key] = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let current = await TextPreprocessor.shared.getWordMap()
        let merged = KeyedImportMerger.merge(existing: current, imported: incoming, mode: mode)
        // Ghi cả bảng + xoá cache phiên âm cùng lượt (đường cũ ghi plist rồi `loadResources()` không xoá cache).
        try await TextPreprocessor.shared.replaceAllWords(merged.values)
        return merged.summary
    }

    /// Nhập vào từ điển VieNeu-TTS. `fileWords` là bảng vừa đọc từ file (chưa chuẩn hoá khoá).
    static func importVieNeu(_ fileWords: [String: String], mode: DataImportMode) async throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = VieNeuJapaneseDictionary.normalizedKey(rawKey)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { continue }
            incoming[key] = value
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let current = await VieNeuJapaneseDictionary.shared.all()
        let merged = KeyedImportMerger.merge(existing: current, imported: incoming, mode: mode)
        try await VieNeuJapaneseDictionary.shared.replaceAll(merged.values)
        return merged.summary
    }

    /// Nhập vào từ điển vtts. `fileWords` là bảng vừa đọc từ file (chưa chuẩn hoá khoá).
    static func importVtts(_ fileWords: [String: String], mode: DataImportMode) async throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = VttsPhoneticDictionary.normalizedKey(rawKey)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { continue }
            incoming[key] = value
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let current = await VttsPhoneticDictionary.shared.all()
        let merged = KeyedImportMerger.merge(existing: current, imported: incoming, mode: mode)
        try await VttsPhoneticDictionary.shared.replaceAll(merged.values)
        return merged.summary
    }

    /// Nhập vào từ điển ViPocket. `fileWords` là bảng vừa đọc từ file (chưa chuẩn hoá khoá).
    static func importViPocket(_ fileWords: [String: String], mode: DataImportMode) async throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = ViPocketPhoneticDictionary.normalizedKey(rawKey)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { continue }
            incoming[key] = value
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let current = await ViPocketPhoneticDictionary.shared.all()
        let merged = KeyedImportMerger.merge(existing: current, imported: incoming, mode: mode)
        try await ViPocketPhoneticDictionary.shared.replaceAll(merged.values)
        return merged.summary
    }

    /// Nhập vào từ điển VietTiny. `fileWords` là bảng vừa đọc từ file (chưa chuẩn hoá khoá).
    static func importVietTiny(_ fileWords: [String: String], mode: DataImportMode) async throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = VietTinyPhoneticDictionary.normalizedKey(rawKey)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { continue }
            incoming[key] = value
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let current = await VietTinyPhoneticDictionary.shared.all()
        let merged = KeyedImportMerger.merge(existing: current, imported: incoming, mode: mode)
        try await VietTinyPhoneticDictionary.shared.replaceAll(merged.values)
        return merged.summary
    }

    /// Nhập vào từ điển DongLao. `fileWords` là bảng vừa đọc từ file (chưa chuẩn hoá khoá).
    static func importDongLao(_ fileWords: [String: String], mode: DataImportMode) async throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = DongLaoPhoneticDictionary.normalizedKey(rawKey)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { continue }
            incoming[key] = value
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let current = await DongLaoPhoneticDictionary.shared.all()
        let merged = KeyedImportMerger.merge(existing: current, imported: incoming, mode: mode)
        try await DongLaoPhoneticDictionary.shared.replaceAll(merged.values)
        return merged.summary
    }

    /// Nhập vào từ điển phiên âm riêng của Siri / Google / một TTS tiện ích (`TTSToolPhoneticDictionary`, 1.3.1211) — khoá
    /// như vtts (giữ dấu).
    static func importTool(_ fileWords: [String: String], tool: String, mode: DataImportMode) throws -> KeyedImportSummary {
        var incoming: [String: String] = [:]
        for (rawKey, rawValue) in fileWords {
            let key = TTSToolPhoneticDictionary.normalizedKey(rawKey)
            let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else { continue }
            incoming[key] = value
        }
        guard !incoming.isEmpty else { throw Failure.empty }

        let store = TTSToolPhoneticDictionary.shared
        let merged = KeyedImportMerger.merge(existing: store.all(tool: tool), imported: incoming, mode: mode)
        try store.replaceAll(tool: tool, merged.values)
        return merged.summary
    }
}

extension PhoneticDictionaryImporter {
    /// **Chia sẻ/nhập từ điển phiên âm giữa các TTS** (1.3.1390, anh Bửu): đọc bảng
    /// của trình nguồn rồi nhập vào trình đích theo đúng ba `DataImportMode` như nhập
    /// file, khoá chuẩn hoá theo đích (đường `import…` của đích lo). Danh sách trình
    /// lấy từ `OfflineTTSRegistry` — thêm trình offline mới là tự có trong danh sách.
    static func words(tool: String) async -> [String: String] {
        switch tool {
        case "nghitts": return await TextPreprocessor.shared.getWordMap()
        case "vieneu": return await VieNeuJapaneseDictionary.shared.all()
        case TTSManager.VttsSettings.tool: return await VttsPhoneticDictionary.shared.all()
        case TTSManager.ViPocketSettings.tool: return await ViPocketPhoneticDictionary.shared.all()
        case TTSManager.VietTinySettings.tool: return await VietTinyPhoneticDictionary.shared.all()
        case TTSManager.DongLaoSettings.tool: return await DongLaoPhoneticDictionary.shared.all()
        default: return [:]
        }
    }

    static func importFromTTS(
        sourceTool: String, to destinationTool: String, mode: DataImportMode
    ) async throws -> KeyedImportSummary {
        let sourceWords = await words(tool: sourceTool)
        guard !sourceWords.isEmpty else { throw Failure.empty }
        switch destinationTool {
        case "nghitts": return try await importNghiTTS(sourceWords, mode: mode)
        case "vieneu": return try await importVieNeu(sourceWords, mode: mode)
        case TTSManager.VttsSettings.tool: return try await importVtts(sourceWords, mode: mode)
        case TTSManager.ViPocketSettings.tool: return try await importViPocket(sourceWords, mode: mode)
        case TTSManager.VietTinySettings.tool: return try await importVietTiny(sourceWords, mode: mode)
        case TTSManager.DongLaoSettings.tool: return try await importDongLao(sourceWords, mode: mode)
        default: throw Failure.empty
        }
    }
}
