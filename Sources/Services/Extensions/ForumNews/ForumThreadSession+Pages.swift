import Foundation

/// Thông tin trang + mục Thư viện của phiên chủ đề (tách khỏi `ForumThreadSession.swift` để file chính dưới 400 dòng).
extension ForumThreadSession {
    var totalPages: Int? { pages.totalPages }

    var pageTitle: String { ForumNewsLibraryRecorder.pageTitle(pageIndex: pageIndex, totalPages: pages.totalPages) }

    /// Số trang hiện được trong sheet danh sách trang: có tổng ⇒ tổng; không ⇒ các trang đã biết.
    var listedPageCount: Int { pages.totalPages ?? pages.tokens.count }

    /// Chạm một trang ở sheet danh sách trang: trang đã nằm trong dãy ⇒ chỉ cuộn tới bài **đang hiện** đầu tiên từ trang đó
    /// trở đi (chỉ xem chủ thớt mà trang không có bài chủ thớt ⇒ bài chủ thớt kế tiếp; không có ⇒ bài hiện cuối cùng) — không
    /// bỏ các trang đã tải; trang ngoài dãy ⇒ dựng lại dãy từ trang đó.
    func jump(toPage index: Int) {
        guard phase == .loaded, (firstLoadedPage...lastLoadedPage).contains(index) else {
            open(pageIndex: index)
            return
        }
        if let target = visibleItems.first(where: { $0.pageIndex >= index }) ?? visibleItems.last {
            follow(itemId: target.id)
        }
    }

    var libraryItem: ForumNewsLibraryRecorder.Item {
        ForumNewsLibraryRecorder.Item(
            bookId: bookId, kind: .forum, packageId: request.packageId, detailUrl: request.detailUrl,
            title: request.title ?? "", author: request.author ?? "", coverUrl: request.coverUrl ?? "",
            sourceName: request.sourceName, host: request.host
        )
    }
}
