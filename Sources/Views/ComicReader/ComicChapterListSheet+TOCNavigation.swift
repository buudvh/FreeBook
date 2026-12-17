import SwiftUI

/// Đầu panel + nút cuộn của mục lục truyện tranh — cùng kiểu mục lục Reader 1.3.1371 (1.3.1373, anh Bửu: "Làm mục lục
/// truyện tranh giống vậy luôn"; khuôn ở `ReaderChapterListView+TOCHeader`):
/// - **Chip "Mục lục"** với badge số chương đọc được ở góc trên phải (`ChapterTOCTabChip`) — truyện tranh không có tab Dấu
///   trang / Ghi chú nên chỉ một chip, luôn đang chọn.
/// - **Không còn hàng tiêu đề "Mục lục (N chương)"** (`ChapterTOCPanelHeader`): ô tìm ngay dưới chip, nút đảo thứ tự ⇅ thế
///   chỗ kính lúp (`ChapterTOCSearchField.sortToggle`).
/// - **Đáy danh sách**: viên "về chương đang đọc" góc trái (mới với truyện tranh — chỉ hiện khi hàng chương đang mở đã cuộn
///   khuất, đếm bằng `ChapterTOCVisibleRows` theo `ComicChapterEntry.index` = id hàng của `List`), góc phải cột ⤒ ⤓
///   (`ChapterTOCJumpButtons`): đầu / cuối các hàng **đang hiện** (`rows` đã lọc theo ô tìm, đúng thứ tự đang chọn, dòng
///   nhóm tính như hàng thường).
extension ComicChapterListSheet {

    // MARK: - Chip + ô tìm

    var chapterTabBar: some View {
        HStack(spacing: ChapterTOCTabChip.spacing) {
            ChapterTOCTabChip(
                title: "Mục lục",
                count: readableChapterCount,
                isSelected: true,
                palette: Self.palette,
                baseFill: Self.theme.backgroundColor
            )
            Spacer(minLength: 0)
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        // Chừa chỗ cho badge chồng lên mép trên chip.
        .padding(.top, ChapterTOCTabChip.topPadding)
    }

    var chapterSearchRow: some View {
        let total = readableChapterCount
        return ChapterTOCSearchField(
            text: $searchQuery,
            placeholder: total > 0 ? "Tìm kiếm \(total) chương" : "Tìm kiếm chương",
            palette: Self.palette,
            // Thứ tự là `Binding` của màn đọc (giữ suốt phiên đọc).
            sortToggle: ChapterTOCSearchField.SortToggle(isAscending: isAscending) { isAscending.toggle() }
        )
        // Ô tìm tự đệm phải 6 (bù lề phải hẹp ở màn khác) — panel này lề hai bên bằng nhau.
        .padding(.trailing, -6)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    // MARK: - Viên về chương đang đọc

    /// Đặt trong `overlay(alignment: .bottomLeading)` của danh sách.
    func currentChapterPillSlot(proxy: ScrollViewProxy) -> some View {
        ChapterTOCCurrentChapterPillSlot(rows: visibleRows, isEnabled: hasBuiltRows && currentIndex >= 0) {
            ChapterTOCCurrentChapterPill(
                title: currentChapterTitle,
                chapterIndex: currentIndex,
                isDark: true,
                tint: Self.palette.title,
                action: { jumpToCurrentChapter(proxy: proxy) },
                edge: .leading
            )
        }
    }

    /// Tên chương đang mở như hàng của nó (QT / tiện ích dịch) — chỉ tính khi viên có mặt (closure của chỗ đặt viên).
    private var currentChapterTitle: String {
        let entry: ComicChapterEntry?
        if chapters.indices.contains(currentIndex), chapters[currentIndex].index == currentIndex {
            entry = chapters[currentIndex]
        } else {
            entry = chapters.first { $0.index == currentIndex }
        }
        return entry.map { extensionText.chapterTitle($0, translated: isTranslationEnabled) } ?? ""
    }

    /// Chạm viên: đang lọc theo ô tìm ⇒ xoá chữ tìm, cuộn sau khi hàng của mục lục đủ dựng xong (`rowsRevision` — mục lục
    /// dài dựng ngoài main nên không chờ một nhịp cố định được); không lọc ⇒ cuộn ngay.
    private func jumpToCurrentChapter(proxy: ScrollViewProxy) {
        AppLogger.shared.log("📚 [ComicTOC] Viên về chương đang đọc (chương \(currentIndex + 1))")
        guard !trimmedQuery.isEmpty else {
            searchQuery = ""
            proxy.scrollTo(currentIndex, anchor: .center)
            scheduleCurrentRowCheck(delay: 0.3)
            return
        }
        pendingScrollToCurrent = true
        searchQuery = ""
    }

    /// Hàng của mục lục vừa dựng lại (tìm, đảo thứ tự, mục lục đổi): kiểm lại viên; có lượt cuộn của viên đang chờ thì cuộn.
    func handleRowsRebuilt(proxy: ScrollViewProxy) {
        scheduleCurrentRowCheck()
        guard pendingScrollToCurrent, trimmedQuery.isEmpty else { return }
        pendingScrollToCurrent = false
        DispatchQueue.main.async {
            proxy.scrollTo(currentIndex, anchor: .center)
            scheduleCurrentRowCheck(delay: 0.3)
        }
    }

    /// Hàng `index` hiện ra / khuất đi: ghi vào bộ đếm; là hàng chương đang mở ⇒ hẹn kiểm lại viên.
    func trackRowVisibility(_ index: Int, appeared: Bool) {
        if appeared { visibleRows.appeared(index) } else { visibleRows.disappeared(index) }
        guard index == currentIndex else { return }
        scheduleCurrentRowCheck()
    }

    /// Hẹn tính lại "hàng chương đang mở còn hiện" (gộp trong `delay`); đổi thì viên hiện / ẩn tức thì, không hiệu ứng.
    func scheduleCurrentRowCheck(delay: TimeInterval = 0.15) {
        visibleRows.scheduleCheck(index: currentIndex, delay: delay)
    }

    // MARK: - ⤒ ⤓

    /// Đặt trong `overlay(alignment: .bottomTrailing)` của danh sách.
    func jumpButtons(proxy: ScrollViewProxy) -> some View {
        ChapterTOCJumpButtons(
            isDark: true,
            tint: Self.palette.title,
            onTop: { scrollToEdge(top: true, proxy: proxy) },
            onBottom: { scrollToEdge(top: false, proxy: proxy) }
        )
    }

    /// Hàng đầu / cuối đang hiện — `rows` đã đủ (mục lục truyện tranh dựng hết hàng một lần, không phân trang).
    private func scrollToEdge(top: Bool, proxy: ScrollViewProxy) {
        guard let target = top ? rows.first : rows.last else { return }
        AppLogger.shared.log("📚 [ComicTOC] Nút \(top ? "lên đầu" : "xuống cuối") (\(rows.count) hàng)")
        proxy.scrollTo(target.index, anchor: top ? .top : .bottom)
        scheduleCurrentRowCheck(delay: 0.3)
    }
}
