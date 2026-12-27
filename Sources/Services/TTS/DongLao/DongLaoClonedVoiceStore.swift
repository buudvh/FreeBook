import Foundation

/// Kho **giọng clone DongLao** — embedding prompt `[frames, 64]` do encoder ONNX tạo từ mẫu
/// thu âm / file (`DongLaoVoiceEncoder`), lưu bền vững như giọng preset để chọn / thử /
/// làm giọng dự phòng như giọng thường.
///
/// Bố cục: `FreeBook/TTS/DongLao/ClonedVoices/<id>.npy` (row-major, `fortran_order: False`)
/// + `index.json` (`[{id, name, createdAt}]`). Id tiền tố `clone-` + UUID nên không đụng
/// 40 giọng preset. Xoá model DongLao **không** xoá giọng clone (dữ liệu người dùng, khuôn
/// giọng nhân bản VieNeu nằm ngoài gói model); xoá từng giọng ở màn chọn giọng.
enum DongLaoClonedVoiceStore {
    struct Record: Codable, Sendable {
        let id: String
        var name: String
        let createdAt: Date
    }

    static let idPrefix = "clone-"
    private static let indexFileName = "index.json"

    static func isClonedVoiceID(_ id: String) -> Bool {
        id.hasPrefix(idPrefix)
    }

    static func directoryURL() throws -> URL {
        let directory = try DongLaoModelStore.directoryURL()
            .appendingPathComponent("ClonedVoices", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func voiceURL(voiceID: String) throws -> URL {
        try directoryURL().appendingPathComponent("\(voiceID).npy")
    }

    /// Mọi giọng clone còn file embedding hợp lệ, mới nhất trước.
    static func records() -> [Record] {
        loadIndex()
            .filter { DongLaoModelStore.isVoiceInstalled(voiceID: $0.id) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    static func record(id: String) -> Record? {
        guard isClonedVoiceID(id) else { return nil }
        return loadIndex().first { $0.id == id }
    }

    /// Giọng clone dưới dạng `DongLaoVoiceCatalog.Voice` để mọi màn dùng chung một kiểu.
    static func voices() -> [DongLaoVoiceCatalog.Voice] {
        records().map { record in
            DongLaoVoiceCatalog.Voice(
                id: record.id, name: record.name, gender: .female,
                age: "Clone", pitch: "Clone", isCloned: true
            )
        }
    }

    /// Lưu embedding mới thành giọng clone có tên; trả bản ghi đã lưu.
    @discardableResult
    static func save(name: String, embedding: DongLaoVoiceCatalog.Embedding) throws -> Record {
        let record = Record(
            id: idPrefix + UUID().uuidString.lowercased(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            createdAt: Date()
        )
        let url = try voiceURL(voiceID: record.id)
        try npyData(embedding).write(to: url, options: .atomic)
        var index = loadIndex()
        index.append(record)
        try saveIndex(index)
        AppLogger.shared.log("🗣️ [DongLao] Đã lưu giọng clone \(record.id) frames=\(embedding.frames)")
        return record
    }

    /// Đổi tên giọng clone (chỉ mục index; id không đổi nên lựa chọn đang trỏ không đụng).
    /// Tên trùng giọng clone / preset khác (không phân biệt hoa thường) ⇒ ném lỗi.
    static func rename(voiceID: String, to name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isClonedVoiceID(voiceID), !trimmed.isEmpty else {
            throw RenameError.invalidName
        }
        var index = loadIndex()
        guard let position = index.firstIndex(where: { $0.id == voiceID }) else { return }
        let taken = index.filter { $0.id != voiceID }.map(\.name)
            + DongLaoVoiceCatalog.voices.map(\.name)
        guard !taken.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            throw RenameError.duplicateName(trimmed)
        }
        index[position].name = trimmed
        try saveIndex(index)
        AppLogger.shared.log("🗣️ [DongLao] Đã đổi tên giọng clone \(voiceID) thành \(trimmed)")
    }

    enum RenameError: LocalizedError {
        case invalidName
        case duplicateName(String)

        var errorDescription: String? {
            switch self {
            case .invalidName: return "Tên giọng không hợp lệ."
            case .duplicateName(let name): return "Đã có giọng tên “\(name)”. Đặt tên khác."
            }
        }
    }

    /// Xoá một giọng clone (file embedding + mục index). Không đụng encoder / model.
    static func delete(voiceID: String) throws {
        guard isClonedVoiceID(voiceID) else { return }
        let url = try voiceURL(voiceID: voiceID)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        try saveIndex(loadIndex().filter { $0.id != voiceID })
        AppLogger.shared.log("🗣️ [DongLao] Đã xoá giọng clone \(voiceID)")
    }

    /// Thêm giọng từ bản sao lưu, giữ nguyên id. `directory` chứa `<id>.npy`. Id đã có ⇒ bỏ qua; trùng tên ⇒ thêm số; file
    /// giọng hỏng ⇒ bỏ qua. Trả số giọng đã thêm.
    static func mergeRestored(_ incoming: [Record], from directory: URL) throws -> Int {
        var index = loadIndex()
        var added = 0
        for var record in incoming where !index.contains(where: { $0.id == record.id }) {
            let fileName = "\(record.id).npy"
            guard isClonedVoiceID(record.id), BackupVoiceArchiver.isSafeFileName(fileName),
                  let data = try? Data(contentsOf: directory.appendingPathComponent(fileName)),
                  DongLaoVoiceCatalog.parseVoiceEmbedding(data) != nil else {
                AppLogger.shared.log("❌ [Restore] Giọng DongLao \(record.id) không đọc được, bỏ qua")
                continue
            }
            record.name = BackupVoiceArchiver.uniqueName(
                record.name, taken: index.map(\.name) + DongLaoVoiceCatalog.voices.map(\.name)
            )
            try data.write(to: voiceURL(voiceID: record.id), options: .atomic)
            index.append(record)
            added += 1
        }
        if added > 0 { try saveIndex(index) }
        return added
    }

    // MARK: - Index

    private static func loadIndex() -> [Record] {
        guard let url = try? directoryURL().appendingPathComponent(indexFileName),
              let data = try? Data(contentsOf: url),
              let records = try? JSONDecoder().decode([Record].self, from: data) else {
            return []
        }
        return records
    }

    private static func saveIndex(_ records: [Record]) throws {
        let url = try directoryURL().appendingPathComponent(indexFileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(records).write(to: url, options: .atomic)
    }

    /// File `.npy` v1.0 float32 row-major `[frames, 64]` — đúng định dạng
    /// `DongLaoVoiceCatalog.parseVoiceEmbedding` đọc và upstream `save_voice` ghi.
    private static func npyData(_ embedding: DongLaoVoiceCatalog.Embedding) -> Data {
        let dict = "{'descr': '<f4', 'fortran_order': False, 'shape': (\(embedding.frames), \(DongLaoModelStore.voiceDim)), }"
        // Header đệm khoảng trắng + '\n' cho tổng (magic 6 + version 2 + độ dài 2 + header) tròn 64.
        var header = dict
        let totalWithoutHeader = 10
        let padding = (64 - (totalWithoutHeader + header.count + 1) % 64) % 64
        header += String(repeating: " ", count: padding) + "\n"
        var data = Data([0x93])
        data.append(Data("NUMPY".utf8))
        data.append(Data([1, 0]))
        var headerLength = UInt16(header.count).littleEndian
        data.append(Data(bytes: &headerLength, count: 2))
        data.append(Data(header.utf8))
        embedding.samples.withUnsafeBufferPointer { buffer in
            data.append(Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size))
        }
        return data
    }
}
