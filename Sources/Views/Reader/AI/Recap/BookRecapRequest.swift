import Foundation

/// Truyện và chỗ đang đọc của một lần mở "Trước đó có gì?".
struct BookRecapRequest: Equatable {
    let bookId: String
    let packageId: String
    /// Chương đang đọc (từ 0): AI chỉ đọc các chương trước nó.
    let chapterIndex: Int
    let chapterTitle: String
}
