import Foundation

/// Một nguồn **nối trang** của feed: chỗ feed gọi tiếp khi còn ≤ 3 video (hợp đồng: gọi lại đúng script với `data2`).
/// Mỗi case mang đủ thứ để gọi trang **kế tiếp** (không phải trang vừa hiện) — `ShortFeedPager` đi lần lượt các nguồn
/// trong `ShortFeedLaunch.continuations`, hết nguồn này mới sang nguồn sau.
///
/// - `.listScript`: script danh sách qua `SourceRuntime.executeCustomScript` (tab home, thể loại, "Xem thêm" — kể cả
///   `more` kiểu `list` của section Khám phá, bắt đầu từ trang 1). `page` = số trang sẽ tải (đếm từ 1, thay `{0}` của
///   `input`), `token` = `data2` của trang trước (`nil` ở trang 1 / khi chỉ phân trang bằng `{0}`).
/// - `.search`: tìm trong **một** nguồn (`SourceRuntime.searchPage`) — `page` / `token` như trên (token `nil` ⇒ số trang).
/// - `.exploreSection`: section Khám phá **tự nạp** (cuối, xếp dọc, có `data2`): `ExtensionManager.exploreSectionPage`
///   với `token` = `data2` lượt trước. Section có sẵn `items` không có token thì không nối kiểu này — chỉ nối `more`.
enum ShortFeedPageSource: Hashable, Sendable {
    case listScript(script: String, input: String, page: Int, token: String?)
    case search(query: String, page: Int, token: String?)
    case exploreSection(ExploreSection, token: String)

    /// Mô tả ngắn cho log (không ghi token đầy đủ — có thể là URL kèm khoá).
    var logLabel: String {
        switch self {
        case .listScript(let script, _, let page, _):
            return "danh sách \(script) trang \(page)"
        case .search(let query, let page, _):
            return "tìm «\(query.prefix(40))» trang \(page)"
        case .exploreSection(let section, _):
            return "section khám phá \(section.id)"
        }
    }
}
