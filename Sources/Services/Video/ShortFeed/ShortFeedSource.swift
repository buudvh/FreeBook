import Foundation
import SwiftData

/// Phần **khác nhau** giữa các kiểu feed dọc — `ShortFeedModel` lo phần chung (trang, phát, tải trước, vòng đời).
///
/// - Feed item `type: "short"` (`ShortFeedItemsSource`): hết video thì lặp (`.loop`), không ghi tiến độ, lưu = đưa phim lên
///   Kệ (`VideoWatchShelfAdder`), luôn track đầu.
/// - Phim ngắn nhiều tập (đợt P6, `ShortDramaFeedSource`): trang là tập (`ShortFeedEntry.Target.episode`), hết tập tự sang
///   tập kế (`.advance`), ghi tập + giây đang xem qua `noteProgress`, mở lại đúng giây (`startSeconds`), server đã nhớ
///   (`resolveRequest(…).preferredServerTitle`), tiêu đề "Tập i/N" (`headerTitle`).
///
/// Mọi hàm chạy trên main actor; ghi SwiftData (nếu có) đi qua coordinator như mọi nơi khác.
@MainActor
protocol ShortFeedSource: AnyObject {
    var packageId: String { get }
    var sourceName: String { get }
    /// Hết video của trang đang xem: lặp lại hay sang trang kế.
    var endAction: ShortFeedModel.EndAction { get }
    /// Còn nguồn nối trang để gọi (`loadMore` có thể trả thêm mục).
    var canLoadMore: Bool { get }

    /// Trang feed mới (đã bỏ trùng với mọi mục nguồn đã đưa ra); `[]` ⇒ đã cạn.
    func loadMore() async -> [ShortFeedEntry]
    /// Đầu vào cho `ShortFeedResolver` (id / link sách cho ngữ cảnh nguồn, server ưu tiên).
    func resolveRequest(for entry: ShortFeedEntry, onScreen: Bool) -> ShortFeedResolver.Request
    /// Giây bắt đầu phát lần đầu của trang (mở lại phim ngắn nhiều tập); `nil` ⇒ từ đầu.
    func startSeconds(for entry: ShortFeedEntry) -> Double?
    /// Nhịp 0,5 s của trang đang xem + lúc rời trang / đóng feed (`isFinal`). Feed item không ghi gì.
    func noteProgress(_ entry: ShortFeedEntry, seconds: Double, duration: Double, isFinal: Bool)
    /// Trang này đã ở trên Kệ chưa (vẽ nút lưu xanh).
    func isSaved(_ entry: ShortFeedEntry, in context: ModelContext) -> Bool
    /// Lưu (nút lưu / chạm đúp). Toast thuộc View ⇒ trả `Outcome`.
    func save(_ entry: ShortFeedEntry, modelContainer: ModelContainer) async -> VideoWatchShelfAdder.Outcome
    /// Màn xem phim của trang (nút ⓘ).
    func watchRequest(for entry: ShortFeedEntry) -> VideoWatchRequest
    /// Dòng tiêu đề thanh trên ("Tập i/N" của phim nhiều tập); `nil` ⇒ không có.
    func headerTitle(for entry: ShortFeedEntry, index: Int, total: Int) -> String?
}
