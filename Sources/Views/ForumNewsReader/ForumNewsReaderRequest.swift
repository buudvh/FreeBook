import Foundation

/// Mở màn đọc chủ đề diễn đàn / bài báo (`ForumNewsReaderScreen`): từ item danh sách (`ContentDetailRouter`) hoặc từ Kệ /
/// Lịch sử (`BookContentDestination`). `bookId` rỗng ⇒ màn tự tra / tạo `Book` theo (tiện ích, link) như màn xem phim.
struct ForumNewsReaderRequest: Equatable {
    var kind: ExtensionContentKind
    var packageId: String
    /// Link chủ đề / bài báo **nguyên văn** như item (khoá nhận diện sách, đưa thẳng vào `posts.js` / `article.js`).
    var detailUrl: String
    var sourceName: String
    var host: String?
    /// Tên / bìa / tác giả của item — hợp đồng: `article.js` không trả thì dùng của item; ghi vào `Book` lịch sử.
    var title: String?
    var coverUrl: String?
    var author: String?
    var bookId: String = ""
    /// Mở từ Kệ: trang (0-based) + bài đang đọc.
    var startPageIndex: Int?
    var startPostIndex: Int?
}
