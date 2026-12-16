import Foundation

/// Ảnh chụp các chương **đã tải** của một truyện cho màn "Chương đã tải" (1.3.1364) — dựng ngoài main bởi
/// `DownloadedChapterCoordinator.listing`, bất biến.
struct DownloadedChapterListing: Sendable, Equatable {
    struct Item: Identifiable, Sendable, Equatable {
        /// Chỉ số **logic** của chương trong mục lục (`StoredChapterSnapshot.index`).
        let index: Int
        /// Tên chương đã qua pipeline (bản dịch lưu / dịch sống / chữ đã chuyển), rỗng ⇒ "Chương N".
        let title: String
        /// Truyện chữ: độ dài nội dung trong file `.bin`; truyện tranh: dung lượng đĩa của thư mục ảnh.
        let bytes: Int64

        var id: Int { index }
    }

    /// Xếp theo thứ tự mục lục.
    let items: [Item]
    /// Số chương của mục lục (không tính dòng nhóm `section`).
    let chapterCount: Int

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.bytes } }

    static let empty = DownloadedChapterListing(items: [], chapterCount: 0)

    /// "8,4 MB" — cùng kiểu số với màn Dung lượng.
    static func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(bytes, 0), countStyle: .file)
    }
}
