import Foundation
import CryptoKit

public actor BookBinManager {
    public static let shared = BookBinManager()

    private let fileManager = FileManager.default

    private var booksDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("books", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        }
        return dir
    }

    private init() {}

    private func sha256Hex(_ string: String) -> String {
        let inputData = Data(string.utf8)
        let hashed = SHA256.hash(data: inputData)
        return hashed.map { String(format: "%02x", $0) }.joined()
    }

    private func validatePathSafety(for targetURL: URL) throws {
        let canonicalRoot = booksDirectory.standardized.resolvingSymlinksInPath()
        let canonicalTarget = targetURL.standardized.resolvingSymlinksInPath()
        guard canonicalTarget.pathComponents.starts(with: canonicalRoot.pathComponents) else {
            throw NSError(domain: "SecurityError", code: 403, userInfo: [NSLocalizedDescriptionKey: "Truy cập file ngoài thư mục Sandbox bị từ chối."])
        }
    }

    private func migrateLegacyFileIfNecessary(for bookId: String) {
        let newURL = booksDirectory.appendingPathComponent(sha256Hex(bookId) + ".bin")
        let oldURL = booksDirectory.appendingPathComponent("\(bookId).bin")

        guard (try? validatePathSafety(for: newURL)) != nil,
              (try? validatePathSafety(for: oldURL)) != nil else {
            return
        }

        let newExist = fileManager.fileExists(atPath: newURL.path)
        let oldExist = fileManager.fileExists(atPath: oldURL.path)

        if oldExist && !newExist {
            do {
                try fileManager.moveItem(at: oldURL, to: newURL)
                AppLogger.shared.log("🚚 Di chuyển thành công file .bin cũ sang định dạng SHA-256 mới cho sách: \(bookId)")
            } catch {
                AppLogger.shared.log("❌ Lỗi di chuyển file .bin cũ sang mới: \(error.localizedDescription)")
            }
        } else if oldExist && newExist {
            do {
                try fileManager.removeItem(at: oldURL)
            } catch {
                AppLogger.shared.log("❌ Lỗi dọn dẹp file .bin cũ trùng lặp: \(error.localizedDescription)")
                let retryQueueKey = "failed_file_deletions_queue"
                var queue = UserDefaults.standard.stringArray(forKey: retryQueueKey) ?? []
                if !queue.contains(oldURL.path) {
                    queue.append(oldURL.path)
                    UserDefaults.standard.set(queue, forKey: retryQueueKey)
                }
            }
        }
    }

    public func binFilePath(for bookId: String) -> URL {
        migrateLegacyFileIfNecessary(for: bookId)
        return booksDirectory.appendingPathComponent(sha256Hex(bookId) + ".bin")
    }

    /// URL `.bin` đã resolve **và** đã qua `validatePathSafety`, giữ lại theo `bookId`.
    ///
    /// Mỗi lần đọc/ghi một chương trước đây đều chạy lại `binFilePath` ⇒ 2× SHA-256, 2× `validatePathSafety`
    /// (mỗi lần một `resolvingSymlinksInPath`) và 2–3× `fileExists` chỉ để kiểm tra việc di trú file định dạng cũ.
    /// Việc di trú chỉ cần làm **một** lần cho mỗi truyện trong một phiên chạy, còn URL thì thuần tất định
    /// (`booksDirectory` + sha256 của `bookId`), nên kết quả được giữ lại. Vòng lặp xuất TXT hàng nghìn chương
    /// nhờ đó chỉ còn mở `FileHandle`, không còn băm lại đường dẫn từng chương.
    private var resolvedBinURLs: [String: URL] = [:]

    private func resolvedBinURL(for bookId: String) throws -> URL {
        if let cached = resolvedBinURLs[bookId] { return cached }
        let url = binFilePath(for: bookId)
        try validatePathSafety(for: url)
        resolvedBinURLs[bookId] = url
        return url
    }

    public func readChapterContent(bookId: String, offset: Int64, length: Int64) throws -> String {
        guard length > 0 else { return "" }
        let fileURL = try resolvedBinURL(for: bookId)

        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw NSError(domain: "BookBinManager", code: 404, userInfo: [NSLocalizedDescriptionKey: "File .bin không tồn tại cho sách \(bookId)"])
        }

        let fileHandle: FileHandle
        do {
            fileHandle = try FileHandle(forReadingFrom: fileURL)
        } catch {
            FileDescriptorCensus.noteOpenFailure(context: "BookBinManager.read", error: error)
            throw error
        }
        defer { try? fileHandle.close() }

        try fileHandle.seek(toOffset: UInt64(offset))
        guard let data = try fileHandle.read(upToCount: Int(length)) else {
            throw NSError(domain: "BookBinManager", code: 500, userInfo: [NSLocalizedDescriptionKey: "Không thể đọc dữ liệu tại offset \(offset)"])
        }
        // Vùng đã đục lỗ (`punchHoles`) đọc ra byte 0. Chỉ phần thẳng khối bị đục ⇒ đầu / đuôi chương đã xoá có thể còn chữ
        // cũ, nên xét **mọi** byte chứ không chỉ byte đầu; chữ chương không bao giờ chứa NUL.
        if data.contains(0) {
            throw NSError(domain: "BookBinManager", code: 410, userInfo: [NSLocalizedDescriptionKey: "Chương đã bị xoá khỏi file .bin"])
        }

        if let content = String(data: data, encoding: .utf8) {
            return content
        }
        throw NSError(domain: "BookBinManager", code: 501, userInfo: [NSLocalizedDescriptionKey: "Lỗi giải mã UTF-8 cho chương truyện"])
    }

    /// Đọc nhiều đoạn `(offset, length)` của cùng một truyện với **một** `FileHandle` mở một lần (1.3.602) — dùng cho bước
    /// chuẩn bị quét tên riêng nhiều chương, thay cho mỗi chương một lần nhảy actor + `fileExists` + mở/đóng file.
    ///
    /// Trả mảng đúng thứ tự `ranges`: đoạn đọc hỏng hoặc giải mã UTF-8 lỗi ⇒ `nil` (gom thành **một** dòng log ❌ tóm
    /// tắt, không log từng đoạn); `length <= 0` ⇒ chuỗi rỗng như `readChapterContent`. File không có hoặc mở hỏng ⇒ ném
    /// một lần cho cả mảng.
    public func readChapterContents(bookId: String, ranges: [(offset: Int64, length: Int64)]) throws -> [String?] {
        guard !ranges.isEmpty else { return [] }
        let fileURL = try resolvedBinURL(for: bookId)

        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw NSError(domain: "BookBinManager", code: 404, userInfo: [NSLocalizedDescriptionKey: "File .bin không tồn tại cho sách \(bookId)"])
        }

        let fileHandle: FileHandle
        do {
            fileHandle = try FileHandle(forReadingFrom: fileURL)
        } catch {
            FileDescriptorCensus.noteOpenFailure(context: "BookBinManager.readMany", error: error)
            throw error
        }
        defer { try? fileHandle.close() }

        var results: [String?] = []
        results.reserveCapacity(ranges.count)
        var failedCount = 0
        var firstFailure: String?
        for range in ranges {
            guard range.length > 0 else {
                results.append("")
                continue
            }
            var content: String?
            var reason = "giải mã UTF-8 lỗi"
            do {
                try fileHandle.seek(toOffset: UInt64(range.offset))
                if let data = try fileHandle.read(upToCount: Int(range.length)) {
                    if data.contains(0) {
                        reason = "chương đã bị xoá"
                    } else {
                        content = String(data: data, encoding: .utf8)
                    }
                } else {
                    reason = "không có dữ liệu"
                }
            } catch {
                reason = error.localizedDescription
            }
            if content == nil {
                failedCount += 1
                if firstFailure == nil { firstFailure = "offset \(range.offset): \(reason)" }
            }
            results.append(content)
        }

        if failedCount > 0 {
            AppLogger.shared.log("❌ Đọc \(failedCount)/\(ranges.count) chương từ file .bin lỗi (đầu tiên: \(firstFailure ?? "-"))")
        }
        return results
    }

    public func writeChapterContent(bookId: String, content: String) throws -> (offset: Int64, length: Int64) {
        let fileURL = try resolvedBinURL(for: bookId)

        let data = Data(content.utf8)
        let length = Int64(data.count)

        if !fileManager.fileExists(atPath: fileURL.path) {
            fileManager.createFile(atPath: fileURL.path, contents: nil)
        }

        let fileHandle = try FileHandle(forWritingTo: fileURL)
        defer { try? fileHandle.close() }

        try fileHandle.seekToEnd()
        let offset = Int64(try fileHandle.offset())
        try fileHandle.write(contentsOf: data)

        return (offset: offset, length: length)
    }

    /// Lỗi `copyChapterContents` vì file `.bin` của truyện nguồn không còn (khác lỗi mở / ghi tạm thời).
    nonisolated static func isMissingSourceFile(_ error: Error) -> Bool {
        let nsError = error as NSError
        return nsError.domain == "BookBinManager" && nsError.code == 404
    }

    /// Chép nhiều chương của `sourceBookId` sang **cuối** file `.bin` của `targetBookId`, mỗi lô một handle đọc và một
    /// handle ghi (đổi nguồn, 1.3.689). Trước đây mỗi chương mở/đóng hai file và nhảy actor ba lần.
    ///
    /// Trả mảng đúng thứ tự `ranges`: `nil` = đoạn đó đọc thiếu hoặc rỗng, nên không ghi gì. File nguồn không có hoặc mở
    /// hỏng, hay ghi lỗi, thì ném cho cả lô. Các đoạn đã ghi trước chỗ lỗi nằm thừa trong file đích, vì file chỉ ghi thêm.
    public func copyChapterContents(
        from sourceBookId: String,
        to targetBookId: String,
        ranges: [(offset: Int64, length: Int64)]
    ) throws -> [(offset: Int64, length: Int64)?] {
        guard !ranges.isEmpty else { return [] }
        let sourceURL = try resolvedBinURL(for: sourceBookId)
        let targetURL = try resolvedBinURL(for: targetBookId)
        guard fileManager.fileExists(atPath: sourceURL.path) else {
            throw NSError(domain: "BookBinManager", code: 404, userInfo: [NSLocalizedDescriptionKey: "File .bin không tồn tại cho sách \(sourceBookId)"])
        }

        let reader: FileHandle
        do {
            reader = try FileHandle(forReadingFrom: sourceURL)
        } catch {
            FileDescriptorCensus.noteOpenFailure(context: "BookBinManager.copyRead", error: error)
            throw error
        }
        defer { try? reader.close() }

        if !fileManager.fileExists(atPath: targetURL.path) {
            fileManager.createFile(atPath: targetURL.path, contents: nil)
        }
        let writer: FileHandle
        do {
            writer = try FileHandle(forWritingTo: targetURL)
        } catch {
            FileDescriptorCensus.noteOpenFailure(context: "BookBinManager.copyWrite", error: error)
            throw error
        }
        defer { try? writer.close() }
        try writer.seekToEnd()
        var writeOffset = Int64(try writer.offset())

        var results: [(offset: Int64, length: Int64)?] = []
        results.reserveCapacity(ranges.count)
        for range in ranges {
            try autoreleasepool { () throws -> Void in
                guard range.length > 0 else {
                    results.append(nil)
                    return
                }
                try reader.seek(toOffset: UInt64(max(0, range.offset)))
                guard let data = try reader.read(upToCount: Int(range.length)),
                      !data.isEmpty, Int64(data.count) == range.length else {
                    results.append(nil)
                    return
                }
                try writer.write(contentsOf: data)
                results.append((offset: writeOffset, length: range.length))
                writeOffset += range.length
            }
        }
        return results
    }

    /// Trả dung lượng các đoạn `holes` (đã trừ đoạn còn dùng — `DownloadedChapterRemover`) bằng đục lỗ, không dời byte nào
    /// (`FileHolePunchEngine`). Chạy trong actor ⇒ không chen giữa một lượt ghi nối đuôi. Trả số byte đã trả.
    public func punchHoles(bookId: String, holes: [Range<Int64>]) throws -> Int64 {
        guard !holes.isEmpty else { return 0 }
        let fileURL = try resolvedBinURL(for: bookId)
        guard fileManager.fileExists(atPath: fileURL.path) else { return 0 }
        return try FileHolePunchEngine.punch(fileURL: fileURL, ranges: holes)
    }

    /// Dung lượng đĩa thật của file `.bin` một truyện, đọc **đồng bộ** ngoài actor (sheet nhấn giữ đo trước chiều cao nên
    /// không chờ được actor). Cùng đường dẫn với `binFilePath` (sha256 chữ thường); file định dạng cũ chưa di trú ⇒ 0.
    public nonisolated static func allocatedBinSize(bookId: String) -> Int64 {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return 0
        }
        let url = appSupport
            .appendingPathComponent("books", isDirectory: true)
            .appendingPathComponent(bookId.sha256() + ".bin", isDirectory: false)
        guard FileManager.default.fileExists(atPath: url.path) else { return 0 }
        return FileHolePunchEngine.allocatedSize(of: url)
    }

    public func deleteBinFile(for bookId: String) throws {
        resolvedBinURLs.removeValue(forKey: bookId)
        let fileURL = binFilePath(for: bookId)
        let oldURL = booksDirectory.appendingPathComponent("\(bookId).bin")

        try validatePathSafety(for: fileURL)
        try validatePathSafety(for: oldURL)

        var deletionError: Error? = nil

        if fileManager.fileExists(atPath: fileURL.path) {
            do {
                try fileManager.removeItem(at: fileURL)
                AppLogger.shared.log("🗑️ Đã xóa thành công file .bin mới: \(fileURL.path)")
            } catch {
                deletionError = error
                AppLogger.shared.log("❌ Lỗi xóa file .bin mới: \(error.localizedDescription)")
            }
        }

        if fileManager.fileExists(atPath: oldURL.path) {
            do {
                try fileManager.removeItem(at: oldURL)
                AppLogger.shared.log("🗑️ Đã xóa thành công file .bin cũ: \(oldURL.path)")
            } catch {
                if deletionError == nil {
                    deletionError = error
                }
                AppLogger.shared.log("❌ Lỗi xóa file .bin cũ: \(error.localizedDescription)")
            }
        }

        if let error = deletionError {
            throw error
        }
    }
}
