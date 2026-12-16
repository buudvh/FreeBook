import Foundation

/// Phần dùng chung của mọi view section Khám phá: Referer cho bìa, cấu hình chữ Trung và hành động khi chạm item.
/// Gom lại để các view section chỉ nhận `items` + `shape` + context, không lặp tham số.
struct ExploreRenderContext {
    /// `source` của tiện ích — Referer dự phòng khi item không có `host`.
    let sourceHost: String?
    /// Chữ Trung của nguồn (phồn → giản + QT, bộ dịch tiện ích) — `DiscoveryView` giữ và cập nhật.
    let textStore: ExtensionTextTranslationStore
    /// Cỡ từng bố cục theo loại nguồn (`ExploreLayoutSizePreferences`).
    var sizes: ExploreLayoutSizes = .default
    /// Chạm item. Bản đã `scoped(to:items:token:)` gọi `onSelectInSection` kèm section chứa item.
    var onSelect: (ExploreItem) -> Void
    /// Nguồn âm thanh / phim ⇒ item mở được có ⋮ "Thêm vào playlist / Thêm vào kệ" (1.3.810); `nil` với truyện chữ /
    /// truyện tranh.
    var playlist: PlaylistListAddContext? = nil
    /// Tiện ích của trang — dấu "đã đọc" của hàng diễn đàn / tin tức.
    var packageId: String = ""
    /// Nạp một trang của section tự nạp (`script` + `input`, token trang `""` = trang đầu). `nil` ⇒ section tự nạp hiện rỗng.
    var loadSection: ((ExploreSection, String) async throws -> (items: [ExploreItem], next: String?))? = nil
    /// Chạm item **kèm section chứa nó** — feed video ngắn dọc (reels) dựng hàng chờ từ đây: (item, section gốc, các item
    /// đang hiện của section, `data2` trang kế khi section tự nạp còn cuộn tiếp được). Trang đặt; view section gắn vào
    /// `onSelect` bằng `scoped(to:items:token:)`. `nil` ⇒ chỉ có `onSelect`.
    var onSelectInSection: ((ExploreItem, ExploreSection, [ExploreItem], String?) -> Void)? = nil

    /// Bản context của **một section**: `onSelect` gọi `onSelectInSection` kèm `section` (bản gốc — còn `script` / `input`
    /// cho nối trang), `items` (mặc định `section.items`) và `token`. Bản trả về không còn `onSelectInSection` ⇒ gọi lại
    /// lần nữa không đổi gì: section tự nạp bọc trước bằng item + token của nó, `ExploreSectionView` bên trong không đè.
    func scoped(to section: ExploreSection, items: [ExploreItem]? = nil, token: String? = nil) -> ExploreRenderContext {
        guard let onSelectInSection else { return self }
        let sectionItems = items ?? section.items
        var copy = self
        copy.onSelect = { onSelectInSection($0, section, sectionItems, token) }
        copy.onSelectInSection = nil
        return copy
    }

    /// Referer gửi kèm khi tải bìa: host của item → `source` của tiện ích (nhiều CDN trả 403 khi thiếu Referer).
    /// Truyền nguyên văn; `RemoteCoverImage` tự chuẩn hoá về origin.
    func referer(for item: ExploreItem) -> String? {
        ExtensionHostResolver.nonEmpty(item.host) ?? sourceHost
    }

    /// Chuỗi hiển thị: phồn → giản nếu nguồn bật, rồi dịch nếu nguồn bật dịch — bộ dịch tiện ích ⇒ bản QT hiện trước, bản
    /// tiện ích thay khi về. Chỉ gọi trong `body` của view đang hiện (section / thẻ dựng lười) ⇒ không xin mẩu chưa hiện.
    @MainActor
    func display(_ text: String) -> String {
        textStore.text(text, kind: .meta)
    }

    /// Tên truyện / phim / album của item: như `display` rồi viết hoa chữ đầu mỗi từ — cùng kiểu Kệ, Tìm kiếm, Khám phá
    /// dạng danh sách. Mô tả, nhãn, tên section, chip danh mục, tên chủ đề diễn đàn / bài báo vẫn dùng `display`.
    @MainActor
    func displayTitle(_ text: String) -> String {
        DisplayTextFormatter.titleCase(display(text))
    }

    /// Item cho ⋮ "Thêm vào playlist": chỉ khi nguồn có playlist và item mở chi tiết được (không action / action
    /// `detail`) — item action `list` là danh mục, không phải album / phim.
    func playlistItem(for item: ExploreItem) -> ExtensionItemResult? {
        guard playlist != nil, let url = Self.detailUrl(of: item) else { return nil }
        return Self.listItem(item, detailUrl: url)
    }

    /// Link chi tiết khi chạm mở item: không action ⇒ `link`; action `detail` ⇒ `input` (rỗng ⇒ `link`); action khác
    /// hoặc link rỗng ⇒ `nil`.
    static func detailUrl(of item: ExploreItem) -> String? {
        let url: String
        if let action = item.action {
            guard action.kind == .detail else { return nil }
            url = action.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? item.link : action.input
        } else {
            url = item.link
        }
        return url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : url
    }

    /// Item danh sách dựng từ mục Khám phá (như lúc mở chi tiết): `link` = link chi tiết.
    static func listItem(_ item: ExploreItem, detailUrl: String) -> ExtensionItemResult {
        var result = ExtensionItemResult(
            name: item.name,
            author: item.author,
            description: item.description,
            cover: item.cover,
            link: detailUrl,
            host: item.host,
            tag: item.tag,
            type: item.type,
            avatar: item.avatar
        )
        result.forumInfo = item.forumInfo
        return result
    }
}
