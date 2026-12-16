import SwiftUI

/// Feed video ngắn dọc (reels) từ kết quả tìm kiếm: `SearchView` gắn `.shortFeedListContext(searchShortFeedContext)` ở gốc
/// ⇒ `ContentDetailLink` chạm item `type: "short"` của tiện ích video mở feed với cả hàng chờ, không chỉ một video.
///
/// - Tìm **một** nguồn: hàng chờ = mọi item `short` đang hiện của nguồn đó; feed nối trang bằng đúng phân trang của màn
///   (`searchPaging`: trang `pagesLoaded + 1` + token trang kế) ⇒ `ShortFeedPageSource.search`. Hết token ⇒ không nối.
/// - Tìm **tất cả** nguồn: hàng chờ chỉ gồm item `short` **cùng tiện ích** với mục được chạm, không tự tải thêm (tìm mọi
///   nguồn không đi trang kế).
///
/// Mục được chạm tra theo `ExtensionItemResult.id` (UUID của lượt bóc tách, giữ nguyên qua các bản sao). Không thấy (vd item
/// của màn đẩy vào sau, kế thừa environment) ⇒ `nil`: router mở feed một video như khi không có ngữ cảnh.
extension SearchView {
    var searchShortFeedContext: ShortFeedListContext {
        ShortFeedListContext(makeLaunch: { tapped in
            searchAllSources ? allSourcesShortFeedLaunch(tapped) : singleSourceShortFeedLaunch(tapped)
        })
    }

    /// Tìm một nguồn: item của nguồn đang hiện + trang kế của `searchPaging` (cùng từ khoá đã tìm, không phải chữ đang gõ).
    private func singleSourceShortFeedLaunch(_ tapped: ExtensionItemResult) -> ShortFeedLaunch? {
        guard let ext = searchResults.first(where: { $0.result.id == tapped.id })?.ext else { return nil }
        let items = searchResults.filter { $0.ext.packageId == ext.packageId }.map(\.result)
        var continuation: ShortFeedPageSource?
        if let pagingExt = searchPaging.ext, pagingExt.packageId == ext.packageId, let token = searchPaging.nextToken {
            continuation = .search(query: searchPaging.query, page: searchPaging.pagesLoaded + 1, token: token)
        }
        // Cấu hình (bộ lọc tìm kiếm) đúng bản lượt tìm đã dùng — token trang kế sinh ra từ cấu hình đó.
        return ShortFeedLaunch.list(
            items: items,
            tapped: tapped,
            packageId: ext.packageId,
            sourceName: ext.name,
            continuation: continuation,
            configJson: ext.configJson
        )
    }

    /// Tìm tất cả nguồn: chỉ kết quả của nguồn chứa mục được chạm, không nối trang.
    private func allSourcesShortFeedLaunch(_ tapped: ExtensionItemResult) -> ShortFeedLaunch? {
        for (packageId, state) in sourceStates {
            guard case .found(let results) = state, results.contains(where: { $0.id == tapped.id }) else { continue }
            let sourceName = activeExtensions.first(where: { $0.packageId == packageId })?.name ?? ""
            return ShortFeedLaunch.list(
                items: results,
                tapped: tapped,
                packageId: packageId,
                sourceName: sourceName,
                continuation: nil
            )
        }
        return nil
    }
}
