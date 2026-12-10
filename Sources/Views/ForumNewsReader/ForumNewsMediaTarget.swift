import Foundation

/// Ảnh / video / âm thanh đang mở toàn màn từ màn đọc diễn đàn / tin tức (kèm header của bài).
struct ForumNewsMediaTarget: Identifiable, Equatable {
    let url: String
    let headers: [String: String]
    var id: String { url }
}
