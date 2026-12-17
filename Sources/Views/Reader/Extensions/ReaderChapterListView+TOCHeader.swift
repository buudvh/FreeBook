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

    /// Badge góc chồng ra ngoài chip ⇒ chip cách nhau rộng hơn hàng chip thường (8).
    private static let chipSpacing: CGFloat = 18
    private static let jumpButtonSize: CGFloat = 36
    private static let jumpButtonSpacing: CGFloat = 8
    /// Lề dưới danh sách: hàng cuối cuộn lên khỏi cột ⤒ ⤓ (cao hơn viên về chương đang đọc).
    static let tocBottomContentInset: CGFloat =
        jumpButtonSize * 2 + jumpButtonSpacing + ChapterTOCCurrentChapterPill.bottomInset + 8

    // MARK: - Hàng chip

    var chapterTabBar: some View {
        HStack(spacing: Self.chipSpacing) {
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
        .padding(.top, 14)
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

    /// Chip kiểu `ExtensionKindFilterBar` (chữ màu nhấn, nền nhấn ~18%, viền ~60%), màu chữ / vạch theo nền đọc.
    private func tabChip(_ tab: ReaderChapterListTab, title: String, count: Int) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? .accentColor : tocPalette.secondaryText)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Capsule().fill(isSelected ? Color.accentColor.opacity(0.18) : Color.clear))
                .overlay(Capsule().stroke(isSelected ? Color.accentColor.opacity(0.6) : tocPalette.divider, lineWidth: 0.5))
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        countBadge(count, isSelected: isSelected)
                            .offset(x: 10, y: -9)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 0 ? "\(title), \(count)" : title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Badge số đếm cùng màu chip. Nền **đặc** (nền đọc + nền panel) dưới lớp màu để viền chip không lộ qua badge; lớp màu
    /// nhấn chỉ mờ — luật `WHITE_TINT_FILL` không cho tự tô nền màu nhấn đặc.
    private func countBadge(_ count: Int, isSelected: Bool) -> some View {
        Text("\(count)")
            .font(.system(size: 12, weight: .semibold))
            .monospacedDigit()
            .foregroundColor(isSelected ? .accentColor : tocPalette.text)
            .padding(.horizontal, 6)
            .frame(minWidth: 18, minHeight: 18)
            .background {
                ZStack {
                    Capsule().fill(theme.backgroundColor)
                    Capsule().fill(tocPalette.panelFill)
                    Capsule().fill(isSelected ? Color.accentColor.opacity(0.3) : tocPalette.fieldFill)
                }
            }
            .overlay(Capsule().stroke(isSelected ? Color.accentColor.opacity(0.6) : tocPalette.divider, lineWidth: 0.5))
            .fixedSize()
            .accessibilityHidden(true)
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

    /// Cột dọc góc dưới phải danh sách. Neo đĩa nghe như mọi nút nổi góc dưới phải.
    func tocJumpButtons(proxy: ScrollViewProxy) -> some View {
        VStack(spacing: Self.jumpButtonSpacing) {
            jumpButton(systemName: "arrow.up.to.line", label: "Lên đầu mục lục") { scrollToTOCEdge(top: true, proxy: proxy) }
            jumpButton(systemName: "arrow.down.to.line", label: "Xuống cuối mục lục") { scrollToTOCEdge(top: false, proxy: proxy) }
        }
        .mediaDiscAnchor(.button)
        .padding(.trailing, ChapterTOCCurrentChapterPill.trailingInset)
        .padding(.bottom, ChapterTOCCurrentChapterPill.bottomInset)
    }

    private func jumpButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tocPalette.title)
                .frame(width: Self.jumpButtonSize, height: Self.jumpButtonSize)
                .background {
                    FloatingGlassBackground(isDark: theme == .dark, outline: tocPalette.title, shape: AnyShape(Circle()))
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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
