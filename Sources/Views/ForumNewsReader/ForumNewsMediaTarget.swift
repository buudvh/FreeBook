import Foundation

/// Âm thanh đang mở toàn màn từ màn đọc diễn đàn / tin tức (kèm header của bài) — ảnh mở bằng `RichImageGallery`, video
/// phát tại chỗ.
struct ForumNewsMediaTarget: Identifiable, Equatable {
    let url: String
    let headers: [String: String]
    var id: String { url }
}
