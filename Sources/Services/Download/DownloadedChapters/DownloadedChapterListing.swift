import Foundation

/// Ảnh chụp các chương **đã tải** của một truyện cho màn "Chương đã tải" (1.3.1364) — dựng ngoài main bởi
/// `DownloadedChapterCoordinator.listing`, bất biến. Phim dùng chung kiểu này cho màn "Tập đã tải" (1.3.1366,
/// `DownloadedEpisodeCoordinator.listing`): mỗi tập một `Item`, có thêm tập tải dở / đang tải.
struct DownloadedChapterListing: Sendable, Equatable {
    struct Item: Identifiable, Sendable, Equatable {
        /// Chương / tập đã tải trọn vẹn; tập phim còn có bản dở (xoá được) và đang tải (không xoá được).
        enum Status: Sendable, Equatable {
            case complete
            case partial
            case downloading
        }

        /// Chỉ số **logic** của chương trong mục lục (`StoredChapterSnapshot.index`).
        let index: Int
        /// Tên chương đã qua pipeline (bản dịch lưu / dịch sống / chữ đã chuyển), rỗng ⇒ "Chương N".
        let title: String
        /// Truyện chữ: độ dài nội dung trong file `.bin`; truyện tranh: dung lượng đĩa của thư mục ảnh.
        let bytes: Int64
        /// Ghi chú thêm trước dung lượng — phim: mức đã tải ("720p"); rỗng ⇒ chỉ dung lượng.
        var detail: String = ""
        var status: Status = .complete

        var id: Int { index }
        /// Tập đang được tải thì không chọn / xoá được.
        var isDeletable: Bool { status != .downloading }
    }

    /// Xếp theo thứ tự mục lục.
    let items: [Item]
    /// Số chương của mục lục (không tính dòng nhóm `section`).
    let chapterCount: Int
    /// Tên chương đang đọc (đã qua pipeline, rỗng ⇒ "Chương N") — dòng "Đang đọc: …" của màn (1.3.1367); `nil` = không hỏi
    /// (phim) hoặc chương đó không còn trong mục lục.
    var currentChapterTitle: String? = nil

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.bytes } }
    /// Số chương / tập đã tải trọn vẹn (dòng "5 / 24 tập").
    var completedCount: Int { items.reduce(0) { $1.status == .complete ? $0 + 1 : $0 } }

    static let empty = DownloadedChapterListing(items: [], chapterCount: 0)

    /// "8,4 MB" — cùng kiểu số với màn Dung lượng.
    static func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(bytes, 0), countStyle: .file)
    }
}
