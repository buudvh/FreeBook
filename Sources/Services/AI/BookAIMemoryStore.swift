import Foundation
import CryptoKit

/// Quản lý lưu trữ và nạp trí nhớ dài hạn (BookAIMemory) của từng cuốn truyện.
public final class BookAIMemoryStore: Sendable {
    public static let shared = BookAIMemoryStore()

    private var storageDirectory: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("ai_memory", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /// Màn Trí nhớ và công cụ của AI cùng sửa một file ⇒ đọc – sửa – ghi phải trọn một lượt.
    private let lock = NSRecursiveLock()

    private init() {}

    private func sha256Hex(_ string: String) -> String {
        let inputData = Data(string.utf8)
        let hashed = SHA256.hash(data: inputData)
        return hashed.map { String(format: "%02x", $0) }.joined()
    }

    private func fileURL(for bookId: String) -> URL {
        let filename = "\(sha256Hex(bookId)).json"
        return storageDirectory.appendingPathComponent(filename)
    }

    /// Tải trí nhớ của cuốn truyện để hiện / đưa vào prompt; chưa có hoặc đọc lỗi thì trả bản rỗng.
    public func loadMemory(for bookId: String) -> BookAIMemory {
        do {
            return try read(bookId)
        } catch {
            AppLogger.shared.log("❌ Không đọc được trí nhớ AI của sách \(bookId): \(error.localizedDescription)")
            return BookAIMemory(bookId: bookId)
        }
    }

    /// Sửa trí nhớ của truyện trong một lượt đọc – sửa – ghi, trả bản sau khi sửa. File cũ đọc lỗi thì ném lỗi chứ
    /// không ghi đè bằng bản rỗng.
    @discardableResult
    public func update(bookId: String, _ change: (inout BookAIMemory) -> Void) throws -> BookAIMemory {
        lock.lock()
        defer { lock.unlock() }
        var memory = try read(bookId)
        change(&memory)
        memory.updatedAt = Date()
        try write(memory)
        return memory
    }

    /// File của bản cũ (ba ô chữ) được chuyển sang danh sách mục rồi ghi lại, để `id` của mục không đổi giữa hai lần đọc.
    private func read(_ bookId: String) throws -> BookAIMemory {
        lock.lock()
        defer { lock.unlock() }
        let url = fileURL(for: bookId)
        guard FileManager.default.fileExists(atPath: url.path) else { return BookAIMemory(bookId: bookId) }
        let memory = try JSONDecoder().decode(BookAIMemory.self, from: Data(contentsOf: url))
        guard let migrated = memory.migratingLegacyText() else { return memory }
        try write(migrated)
        return migrated
    }

    private func write(_ memory: BookAIMemory) throws {
        try JSONEncoder().encode(memory).write(to: fileURL(for: memory.bookId), options: .atomic)
    }

    /// Chép trí nhớ AI sang truyện mới khi đổi nguồn. **Không** xoá bản cũ (1.3.689: xoá sau mốc chốt, qua `clearMemory`);
    /// truyện mới đã có trí nhớ riêng thì giữ của truyện mới.
    public func copyMemory(from oldBookId: String, to newBookId: String) {
        lock.lock()
        defer { lock.unlock() }
        guard oldBookId != newBookId,
              FileManager.default.fileExists(atPath: fileURL(for: oldBookId).path),
              !FileManager.default.fileExists(atPath: fileURL(for: newBookId).path) else { return }
        do {
            let old = try read(oldBookId)
            try write(BookAIMemory(id: old.id, bookId: newBookId, entries: old.entries))
            AppLogger.shared.log("Đã chép trí nhớ AI từ \(oldBookId) sang \(newBookId)")
        } catch {
            AppLogger.shared.log("❌ Lỗi chép trí nhớ AI từ \(oldBookId) sang \(newBookId): \(error.localizedDescription)")
        }
    }

    /// Xóa trí nhớ của cuốn truyện.
    public func clearMemory(for bookId: String) {
        let url = fileURL(for: bookId)
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Trí nhớ tổng (Global AI Memory)

    public static let defaultGlobalMemoryPrompt = """
    Khi tôi yêu cầu “lọc tên riêng” hoặc các câu có ý nghĩa tương tự như “lọc name”, “tìm tên”, “trích xuất tên”, “lấy tên riêng”, “lọc thực thể tên”, “extract name”…

    - Chỉ trả về kết quả, không Markdown, không giải thích, không thêm nội dung trước hoặc sau.
    - Mỗi tên một dòng theo format:
    Tên gốc=Nghĩa
    - Nếu không có tên riêng, trả về:
    Không có name

    Quy tắc:
    - Tên Trung Quốc → Hán Việt.
    - Tên Nhật, Hàn, Anh hoặc tên ngoại quốc viết bằng chữ Hán → phiên âm/cách viết đúng theo ngôn ngữ gốc, không đọc Hán Việt máy móc.
    - “Họ/Tên + đại từ nhân xưng/chức danh/cách gọi” → giữ đúng thứ tự “Họ/Tên + cách gọi tiếng Việt”.
    - Ví dụ:
    何老三=Hà lão tam
    李掌柜=Lý chưởng quầy
    李医生=Lý bác sĩ
    陈教授=Trần giáo sư
    王老板=Vương lão bản
    - Không đảo thành “bác sĩ Lý”, “giáo sư Trần”…
    """

    private var globalMemoryURL: URL {
        storageDirectory.appendingPathComponent("global_memory.txt")
    }

    /// Tải Trí nhớ tổng dùng chung cho mọi truyện. Nếu chưa có hoặc còn dùng prompt JSON cũ, tạo mặc định với quy tắc lọc name.
    public func loadGlobalMemory() -> String {
        let url = globalMemoryURL
        if let data = try? Data(contentsOf: url),
           let text = String(data: data, encoding: .utf8) {
            if text.contains("JSON array") || text.contains("“original”") || text.contains("\"original\"") {
                let defaultPrompt = Self.defaultGlobalMemoryPrompt
                saveGlobalMemory(defaultPrompt)
                return defaultPrompt
            }
            return text
        }
        let defaultPrompt = Self.defaultGlobalMemoryPrompt
        saveGlobalMemory(defaultPrompt)
        return defaultPrompt
    }

    /// Lưu Trí nhớ tổng dùng chung cho mọi truyện.
    public func saveGlobalMemory(_ text: String) {
        let url = globalMemoryURL
        let data = Data(text.utf8)
        try? data.write(to: url, options: .atomic)
    }

    /// Khôi phục Trí nhớ tổng về chỉ dẫn mặc định.
    @discardableResult
    public func resetGlobalMemoryToDefault() -> String {
        let defaultPrompt = Self.defaultGlobalMemoryPrompt
        saveGlobalMemory(defaultPrompt)
        return defaultPrompt
    }
}
