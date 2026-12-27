import SwiftUI
import SwiftData

/// Hai trang **Kệ sách** và **Lịch sử** của `ShelfView`: các trạng thái rỗng, và danh sách dựng qua
/// `ShelfBooksLayoutView` theo kiểu hiển thị đã chọn (danh sách / lưới / chỉ bìa).
///
/// Lọc loại nằm ở nút lọc trên header (`ShelfKindFilterMenuButton`, 1.3.1311 — trước là hàng chip đầu mỗi trang). Hai
/// trang dùng chung một lựa chọn (`shelfKindFilter`); `ShelfKindFilter` được tính một lần mỗi body rồi truyền xuống cả
/// hai. Chủ đề diễn đàn / bài báo vẽ bằng hàng kiểu Khám phá (`forumNewsRows`); đang lọc Diễn đàn / Tin tức ⇒ luôn
/// danh sách (`ShelfKindFilter.forcesList`) như Khám phá.
///
/// Tách khỏi `ShelfView.swift` để file gốc không phình thêm (baseline dòng). `private` trong Swift là phạm vi
/// **file**, nên các `@State` mà khối này chạm tới (`shelfLimit`, `historyLimit`, `readerPresentationRoute`,
/// `actionTarget`, `shelfKindFilter`) là `internal`. Nút ⋮ + chế độ chọn nhiều của hai trang: `ShelfView+Selection.swift`.
@MainActor
extension ShelfView {
    internal func shelfTabView(_ parts: ShelfBookPartition, _ filter: ShelfKindFilter) -> some View {
        Group {
            if parts.isShelfEmpty {
                shelfEmptyState(
                    icon: "books.vertical",
                    title: "Kệ sách của bạn đang trống",
                    message: "Đi tới phần Tìm Kiếm hoặc Khám Phá để thêm các truyện yêu thích vào kệ sách."
                )
            } else {
                Group {
                    if filter.isShelfEmpty {
                        filteredEmptyState(filter, place: "trên kệ")
                    } else {
                        ShelfBooksLayoutView(
                            groups: shelfGroups(filter),
                            extensions: allExtensions,
                            scope: filter.scope,
                            forumNewsRows: true,
                            forcesList: filter.forcesList,
                            hasMore: filter.unpinned.count > shelfLimit,
                            onLoadMore: {
                                shelfLimit += 50
                            },
                            endCaption: Self.endCaption(filter.pinned.count + filter.unpinned.count, paged: filter.unpinned.count > 50),
                            // ⋮ mở sheet tuỳ chọn; nhấn giữ vào chế độ chọn nhiều (`ShelfView+Selection`).
                            onMore: { book in
                                openBookActions(book, mode: .shelf)
                            },
                            selection: selectionConfig(for: .shelf),
                            onTap: { book in
                                newChapters.markSeen(bookId: book.bookId)
                                openReader(book)
                            },
                            onLongPress: { book in
                                enterSelection(book, page: .shelf)
                            }
                        )
                    }
                }
            }
        }
    }

    internal func historyTabView(_ parts: ShelfBookPartition, _ filter: ShelfKindFilter) -> some View {
        Group {
            if parts.history.isEmpty {
                shelfEmptyState(
                    icon: "clock.arrow.circlepath",
                    title: "Lịch sử đọc trống",
                    message: "Lịch sử sẽ tự động ghi nhớ sau khi bạn bắt đầu đọc một chương truyện."
                )
            } else {
                Group {
                    if filter.history.isEmpty {
                        filteredEmptyState(filter, place: "trong lịch sử")
                    } else {
                        ShelfBooksLayoutView(
                            groups: historyGroups(filter),
                            extensions: allExtensions,
                            scope: filter.scope,
                            forumNewsRows: true,
                            forcesList: filter.forcesList,
                            hasMore: filter.history.count > historyLimit,
                            onLoadMore: {
                                historyLimit += 50
                            },
                            endCaption: Self.endCaption(filter.history.count, paged: filter.history.count > 50),
                            onMore: { book in
                                openBookActions(book, mode: .history)
                            },
                            selection: selectionConfig(for: .history),
                            // Lịch sử không `markSeen` — giữ đúng hành vi cũ của hàng lịch sử.
                            onTap: { book in
                                openReader(book)
                            },
                            onLongPress: { book in
                                enterSelection(book, page: .history)
                            }
                        )
                    }
                }
            }
        }
    }

    // MARK: - Nhóm truyện

    /// Dòng "Đã hết · N truyện" chỉ khi danh sách đã qua ít nhất một lượt 50 — kệ ngắn không có dòng thừa.
    private static func endCaption(_ count: Int, paged: Bool) -> String? {
        paged ? "\(count) truyện" : nil
    }

    /// Phân trang 50/lượt (sau khi lọc loại) **chỉ** áp cho nhóm chưa ghim: nhóm ghim luôn hiện đủ vì người dùng chủ
    /// động ghim. Chưa ghim truyện nào thì kệ chỉ có một nhóm không tiêu đề — bố cục giống hệt trước 1.3.334.
    private func shelfGroups(_ filter: ShelfKindFilter) -> [ShelfBooksLayoutView.BookGroup] {
        let visibleUnpinned = Array(filter.unpinned.prefix(shelfLimit))
        guard !filter.pinned.isEmpty else {
            return [ShelfBooksLayoutView.BookGroup(id: "unpinned", books: visibleUnpinned)]
        }
        return [
            ShelfBooksLayoutView.BookGroup(
                id: "pinned",
                header: ShelfBooksLayoutView.Header(
                    title: "Đang ghim",
                    icon: "pin.fill",
                    color: .orange,
                    count: filter.pinned.count,
                    // Kéo thả tự xếp nhóm ghim (`PinnedBooksReorderSheet`); ẩn khi đang chọn nhiều.
                    onReorder: filter.pinned.count > 1 && bookSelection == nil ? { showingPinnedReorder = true } : nil
                ),
                books: filter.pinned
            ),
            ShelfBooksLayoutView.BookGroup(
                id: "unpinned",
                header: ShelfBooksLayoutView.Header(
                    title: "Truyện khác",
                    icon: "books.vertical",
                    color: .secondary,
                    count: filter.unpinned.count
                ),
                books: visibleUnpinned
            )
        ]
    }

    /// Mỗi ngày một nhóm, tiêu đề cùng khuôn với "Đang ghim"/"Truyện khác" — gom nhóm ở `HistoryDayGrouper`, **sau**
    /// khi cắt `historyLimit` (nhóm cuối có thể là một ngày dở, đúng hành vi phân trang cũ).
    private func historyGroups(_ filter: ShelfKindFilter) -> [ShelfBooksLayoutView.BookGroup] {
        HistoryDayGrouper.group(Array(filter.history.prefix(historyLimit))).map { day in
            ShelfBooksLayoutView.BookGroup(
                id: "day-\(day.id)",
                header: ShelfBooksLayoutView.Header(
                    title: day.label,
                    icon: "clock",
                    color: .secondary,
                    count: day.books.count
                ),
                books: day.books
            )
        }
    }

    private func openReader(_ book: Book) {
        readerPresentationRoute = ShelfReaderRoute(resuming: book)
    }

    /// "Đọc tiếp" của sheet tuỳ chọn truyện: y như chạm thẻ của trang mở sheet (Lịch sử không `markSeen`). Sheet còn đang
    /// đóng ⇒ chỉ xếp hàng; `onDismiss` của sheet mới mở màn đọc (cover bật lên lúc sheet đang trượt xuống thì không hiện —
    /// cùng lý do với `queuedBrowserBook`).
    func queueContinueReading(_ book: Book, mode: BookSheetAction.Mode) {
        if mode != .history {
            newChapters.markSeen(bookId: book.bookId)
        }
        queuedReaderRoute = ShelfReaderRoute(resuming: book)
    }

    /// Bấm đọc ở màn tìm trong Kệ: thoát tìm kiếm trước, màn đó trượt đi hẳn (`onDisappear`) mới mở màn đọc — cover bật lên
    /// giữa lúc đang pop dễ không hiện. Bấm liền hai truyện thì giữ truyện đầu.
    func leaveSearchThenRead(_ route: ShelfReaderRoute) {
        guard queuedReaderRoute == nil else { return }
        queuedReaderRoute = route
        showingShelfSearch = false
    }

    /// `onDisappear` cũng chạy khi màn tìm bị trang Chi tiết che ⇒ chỉ làm khi đã thoát tìm kiếm và có truyện chờ.
    func presentReaderQueuedBySearch() {
        guard !showingShelfSearch, let route = queuedReaderRoute else { return }
        queuedReaderRoute = nil
        readerPresentationRoute = route
    }

    // MARK: - Trạng thái rỗng

    /// Lọc loại ra 0 truyện (kệ/lịch sử vẫn còn truyện loại khác, vd chỉ còn truyện NSFW đang ẩn). Nút lọc trên header
    /// vẫn ở đó để chọn lại.
    private func filteredEmptyState(_ filter: ShelfKindFilter, place: String) -> some View {
        let kind = filter.selectedKind ?? .text
        return VStack(spacing: 12) {
            Image(systemName: kind.symbolName)
                .font(.system(size: 44))
                .foregroundColor(.secondary)

            Text("Chưa có \(kind.label.lowercased()) \(place)")
                .font(.headline)
                .multilineTextAlignment(.center)

            Text("Chọn \"Tất cả\" ở nút lọc để xem các truyện khác.")
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Kệ / lịch sử chưa có truyện nào (chưa xét chip) — giữ nguyên trạng thái rỗng cũ.
    private func shelfEmptyState(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 20) {
            Image(systemName: icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 80, height: 80)
                .foregroundColor(.secondary)

            Text(title)
                .font(.title3)
                .fontWeight(.semibold)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxHeight: .infinity)
    }
}
