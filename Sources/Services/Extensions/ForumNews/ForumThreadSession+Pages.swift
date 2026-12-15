import Foundation

/// Thông tin trang + mục Thư viện của phiên chủ đề (tách khỏi `ForumThreadSession.swift` để file chính dưới 400 dòng).
extension ForumThreadSession {
    var totalPages: Int? { pages.totalPages }

    var pageTitle: String { ForumNewsLibraryRecorder.pageTitle(pageIndex: pageIndex, totalPages: pages.totalPages) }

    /// Số trang hiện được trong sheet danh sách trang: có tổng ⇒ tổng; không ⇒ các trang đã biết.
    var listedPageCount: Int { pages.totalPages ?? pages.tokens.count }

    /// Chạm một trang ở sheet danh sách trang: trang đã nằm trong dãy và có bài đang hiện (chỉ xem chủ thớt thì bài chủ thớt)
    /// ⇒ chỉ cuộn tới bài đầu của nó; không ⇒ dựng lại dãy từ trang đó.
    func jump(toPage index: Int) {
        if phase == .loaded, let first = visibleItems.first(where: { $0.pageIndex == index }) {
            follow(itemId: first.id)
        } else {
            open(pageIndex: index)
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
