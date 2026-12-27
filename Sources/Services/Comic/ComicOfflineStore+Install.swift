import Foundation

extension ComicOfflineStore {
    /// Đặt lại toàn bộ ảnh của một truyện nhập từ máy từ thư mục đã giải nén (`<chỉ số chương>/…`, bản tải từ Drive).
    /// Chỉ nhận thư mục chương có manifest đọc được; thay thư mục đang có sau khi bản mới đã đủ.
    static func installBook(fromExtracted extracted: URL, bookId: String) throws {
        let fileManager = FileManager.default
        let names = try fileManager.contentsOfDirectory(atPath: extracted.path)
        let chapters = names.compactMap { Int($0) }.sorted()
        guard !chapters.isEmpty, chapters.allSatisfy({ chapter in
            fileManager.fileExists(atPath: extracted.appendingPathComponent("\(chapter)/\(manifestFileName)").path)
        }) else { throw CocoaError(.fileReadCorruptFile) }
        for name in names where Int(name) == nil {
            try fileManager.removeItem(at: extracted.appendingPathComponent(name))
        }
        let target = bookDirectoryURL(bookId: bookId)
        try fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try deleteBook(bookId: bookId)
        try fileManager.moveItem(at: extracted, to: target)
        ChapterDownloadEventCenter.shared.send(bookId: bookId, chapterIndices: chapters)
    }
}
