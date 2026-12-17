import SwiftUI

/// Đầu panel + nút cuộn của mục lục Reader (1.3.1371, anh Bửu duyệt mockup bản 2: "kiểu B để tiết kiệm diện tích", "nút
/// đảo thế chỗ nút kính lúp ấy", "chuyển nút nhảy đến chương đang đọc qua trái, thêm 2 nút top/down bên phải", "nút
/// top/down hàng dọc"):
/// - **Hàng chip** Mục lục / Dấu trang / Ghi chú, số đếm là **badge góc trên phải** chip (cùng màu chip: chip đang chọn màu
///   nhấn, chip khác màu phụ); số 0 không có badge. Truyện chưa có trong thư viện chỉ còn chip Mục lục (giữ chỗ cho số
///   chương). Viên đỏ "↻ Lỗi | 🧭" (cập nhật mục lục lỗi) ở **hàng nút header** cạnh bìa, trước các nút (`tocRefreshErrorPill`
///   — anh Bửu: "Dời viên lỗi lên hàng nút của header"; cuối hàng chip thì ba chip + viên rộng ~400 pt, quá bề ngang).
/// - **Không còn hàng tiêu đề "Mục lục (N chương)"** (`ChapterTOCPanelHeader` — các mục lục khác vẫn dùng): ô tìm ngay dưới
///   hàng chip, nút đảo thứ tự ⇅ thế chỗ kính lúp (`ChapterTOCSearchField.sortToggle`).
/// - **Đáy danh sách**: viên "về chương đang đọc" sang góc trái (`ChapterTOCCurrentChapterPill.edge`), góc phải là cột dọc ⤒
///   lên đầu / ⤓ xuống cuối mục lục (đang tìm ⇒ đầu / cuối kết quả), luôn có mặt khi mục lục có chương.
extension ReaderChapterListView {

    // MARK: - Hàng chip

    var chapterTabBar: some View {
        HStack(spacing: ChapterTOCTabChip.spacing) {
            tabChip(.chapters, title: "Mục lục", count: store.totalCount)
            if showsAnnotationTabs {
                let value = annotations
                tabChip(.bookmarks, title: "Dấu trang", count: value.bookmarks.count)
                tabChip(.notes, title: "Ghi chú", count: value.notes.count)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        // Chừa chỗ cho badge chồng lên mép trên chip.
        .padding(.top, ChapterTOCTabChip.topPadding)
    }

    /// Cập nhật mục lục lỗi ⇒ nút đỏ gộp "↻ Lỗi | 🧭" (kiểu B, 1.3.1246; lý do ở toast) — đứng ở hàng nút header, trước các
    /// nút. Khung cao 32 như các nút cạnh nó (vùng chạm 36 của viên tràn ra) ⇒ viên hiện / ẩn không làm header cao lên.
    @ViewBuilder
    var tocRefreshErrorPill: some View {
        if !errorMessage.isEmpty {
            ReaderTOCRefreshErrorPill(
                theme: theme,
                link: tocErrorLink,
                onRetry: refreshChapters,
                onOpenLink: openErrorLink
            )
            .frame(height: 32)
        }
    }

    /// Chip có badge góc (`ChapterTOCTabChip`, dùng chung với mục lục truyện tranh), màu chữ / vạch theo nền đọc.
    private func tabChip(_ tab: ReaderChapterListTab, title: String, count: Int) -> some View {
        ChapterTOCTabChip(
            title: title,
            count: count,
            isSelected: selectedTab == tab,
            palette: tocPalette,
            baseFill: theme.backgroundColor,
            action: { selectedTab = tab }
        )
    }

    // MARK: - Ô tìm

    var chapterSearchRow: some View {
        ChapterTOCSearchField(
            text: $searchQuery,
            placeholder: store.totalCount > 0 ? "Tìm kiếm \(store.totalCount) chương" : "Tìm kiếm chương",
            palette: tocPalette,
            // Thứ tự đọc thẳng từ store (sống suốt phiên Reader), không giữ bản sao trong view.
            sortToggle: ChapterTOCSearchField.SortToggle(isAscending: store.isAscending) {
                store.updateSortOrder(isAscending: !store.isAscending)
            }
        )
        // Ô tìm tự đệm phải 6 (bù lề phải hẹp ở màn khác) — panel này lề hai bên bằng nhau.
        .padding(.trailing, -6)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: - ⤒ ⤓

    /// Cột dọc góc dưới phải danh sách (`ChapterTOCJumpButtons`, dùng chung với mục lục truyện tranh).
    func tocJumpButtons(proxy: ScrollViewProxy) -> some View {
        ChapterTOCJumpButtons(
            isDark: theme == .dark,
            tint: tocPalette.title,
            onTop: { scrollToTOCEdge(top: true, proxy: proxy) },
            onBottom: { scrollToTOCEdge(top: false, proxy: proxy) }
        )
    }

    /// Cuộn tới hàng đầu / cuối **đang hiển thị** (theo thứ tự đang chọn). Đang tìm ⇒ đầu / cuối kết quả. Mục lục đủ ⇒ nạp
    /// trang của hàng đích trước (`store.jumpToChapter`, như viên về chương đang đọc) rồi mới `scrollTo` để không cuộn tới
    /// hàng "Đang tải...". Đích là id của `ForEach` (vị trí hiển thị).
    private func scrollToTOCEdge(top: Bool, proxy: ScrollViewProxy) {
        let anchor: UnitPoint = top ? .top : .bottom
        if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let item = top ? store.searchResults.first : store.searchResults.last else { return }
            proxy.scrollTo(item.id, anchor: anchor)
            return
        }
        let total = store.totalCount
        guard total > 0 else { return }
        let displayPosition = top ? 0 : total - 1
        let logicalIndex = store.isAscending ? displayPosition : total - 1 - displayPosition
        AppLogger.shared.log("📑 [ReaderTOC] Nút \(top ? "lên đầu" : "xuống cuối") (vị trí \(displayPosition + 1)/\(total))")
        Task {
            let position = await store.jumpToChapter(index: logicalIndex)
            proxy.scrollTo(position, anchor: anchor)
            scheduleCurrentRowCheck(delay: 0.3)
        }
    }
}
