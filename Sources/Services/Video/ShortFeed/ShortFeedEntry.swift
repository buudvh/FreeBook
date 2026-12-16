import Foundation

/// Một trang của feed video ngắn dọc (reels, hợp đồng tiện ích mục "Short video feed").
///
/// - `id` là **khoá bỏ trùng** của hàng chờ: item danh sách ⇒ link chi tiết đã resolve theo host như lúc `detail` / `toc`
///   sẽ gọi (`ShortFeedItemMapper.key`); tập của phim ngắn nhiều tập ⇒ `"#<chỉ số>@<link tập>"`. Không dùng
///   `ExtensionItemResult.id` (UUID mới mỗi lần parse).
/// - `target` cho bộ phân giải biết phải đi đường nào: `.item` = chưa có tập (mục lục → tập đầu → server đầu → `track`);
///   `.episode` = đã biết tập (bỏ bước mục lục) — dành cho phim ngắn nhiều tập (đợt P6).
/// - Tên / mô tả giữ **nguyên văn** của tiện ích; dịch + viết hoa lúc vẽ.
struct ShortFeedEntry: Identifiable, Hashable, Sendable {
    enum Target: Hashable, Sendable {
        /// Item danh sách `type: "short"`: `detailUrl` nguyên văn (khoá nhận diện sách), `host` của item (rỗng ⇒ `source`).
        case item(detailUrl: String, host: String)
        /// Một tập đã biết (mục lục đã có): chỉ số trong mục lục đủ, tên, link tập nguyên văn, host của dòng.
        case episode(index: Int, title: String, url: String, host: String)
    }

    let id: String
    let name: String
    /// Đã resolve như bìa của item (`ExtensionURLFormatter.resolveAssetURL`).
    let cover: String
    let description: String
    let author: String
    /// Host gửi làm Referer khi tải bìa (host của item → `source`); rỗng ⇒ không gửi.
    let coverReferer: String
    let target: Target

    /// Link chi tiết của item (`nil` với tập — sách của tập do nguồn feed giữ).
    var detailUrl: String? {
        if case .item(let detailUrl, _) = target { return detailUrl }
        return nil
    }

    /// Host của item / dòng tập, rỗng khi tiện ích không trả.
    var host: String {
        switch target {
        case .item(_, let host): return host
        case .episode(_, _, _, let host): return host
        }
    }
}
