import Foundation

/// Một section (một hàng trên màn hình) của trang Khám phá do script `explore` trả về, theo hợp đồng extension
/// (extension-api.md). Parser: `ExtensionManager+Explore.swift`.
struct ExploreSection: Identifiable, Hashable, Sendable {
    /// Kiểu bố cục (`type` của section, không phân biệt hoa thường). Rỗng/lạ ⇒ parser bỏ cả section.
    enum Kind: String, Hashable, Sendable {
        /// Carousel ảnh tràn ngang.
        case banner
        /// Hàng thẻ cuộn ngang.
        case horizontalList = "horizontal_list"
        /// Lưới nhiều cột.
        case grid
        /// Danh sách dọc.
        case list
        /// Danh sách dọc có đánh số thứ hạng.
        case ranking
        /// Hàng chip/thẻ chữ.
        case chip
        /// Tin tức: bài đầu thẻ ảnh lớn, còn lại hàng bài báo (vbook "News & Forum").
        case newsHero = "news_hero"
        /// Tin tức: hàng bài báo (ảnh bên phải; không ảnh ⇒ chỉ chữ).
        case newsList = "news_list"
        /// Diễn đàn: hàng ván (chuyên mục).
        case boardList = "board_list"
        /// Diễn đàn: hàng chủ đề.
        case threadList = "thread_list"

        /// Bố cục xếp dọc — section **cuối** loại này có `script` + `data2` thì cuộn tiếp (hợp đồng "last section scrolls on").
        var isVertical: Bool {
            switch self {
            case .grid, .list, .newsHero, .newsList, .boardList, .threadList: return true
            case .banner, .horizontalList, .ranking, .chip: return false
            }
        }
    }

    /// Hình dạng thẻ của các item. Thiếu/lạ ⇒ `book`.
    enum Shape: String, Hashable, Sendable {
        /// 2:3
        case book
        /// 1:1
        case square
        /// Tròn
        case circle
        /// 16:9
        case movie
        /// 9:16
        case short
    }

    /// `id` của script; rỗng ⇒ `<type>_<vị trí>`; trùng ⇒ parser thêm hậu tố để `ForEach` không vỡ.
    let id: String
    let title: String
    let subtitle: String
    let kind: Kind
    let shape: Shape
    let items: [ExploreItem]
    /// "Xem thêm" ở header section — thường là action `list`.
    let more: ExploreAction?
    /// Section **tự nạp** (hợp đồng: `script` + `input` thay cho `items`): trang hiện trước, section gọi
    /// `script` `execute(input, "")` sau (`ExploreLazySectionView`). Rỗng ⇒ section có sẵn `items`.
    var script: String = ""
    var input: String = ""

    var loadsOnItsOwn: Bool { items.isEmpty && !script.isEmpty }
}
