import SwiftUI

/// Sheet danh sách trang của chủ đề (mockup F4, hàng "Danh sách trang" ở ngăn kéo ⋯ từ 1.3.1273; nấc 0,88 như mục lục
/// Reader, khuôn `ChapterTOCPanel`): có `total_pages` ⇒ Trang 1…N, chạm nhảy trang (trang cuối ghi "cuối"); không có ⇒
/// chỉ các trang đã biết + dòng mờ "Còn trang sau" khi còn token. Trang đang đọc tô màu nhấn; viên "về trang đang đọc" (`ChapterTOCCurrentChapterPill`)
/// chỉ hiện khi hàng đó đã cuộn khuất (luật 1.3.1267).
struct ForumPageListSheet: View {
    let session: ForumThreadSession
    let theme: ReaderTheme
    let onSelect: (Int) -> Void

    @State private var isAscending = true
    @State private var showsCurrentPill = false
    @State private var visibleRows = ChapterTOCVisibleRows()

    private var palette: ChapterTOCPalette { .reader(theme) }

    private var pageIndices: [Int] {
        let indices = Array(0..<max(session.listedPageCount, 1))
        return isAscending ? indices : indices.reversed()
    }

    private var hasUnknownNext: Bool { session.totalPages == nil && session.pages.nextToken != nil }

    var body: some View {
        VStack(spacing: 0) {
            ChapterTOCPanelHeader(
                chapterCount: session.listedPageCount,
                noun: "trang",
                searchText: nil,
                isAscending: isAscending,
                palette: palette,
                onToggleSort: { isAscending.toggle() }
            )
            ScrollViewReader { proxy in
                ZStack(alignment: .bottomTrailing) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            if !isAscending, hasUnknownNext { moreRow }
                            ForEach(pageIndices, id: \.self) { index in
                                row(index)
                                    .id(index)
                                    .onAppear { rowVisibility(index, visible: true) }
                                    .onDisappear { rowVisibility(index, visible: false) }
                            }
                            if isAscending, hasUnknownNext { moreRow }
                        }
                        .padding(.bottom, ChapterTOCCurrentChapterPill.bottomContentInset)
                    }
                    if showsCurrentPill {
                        ChapterTOCCurrentChapterPill(
                            title: session.pageTitle,
                            chapterIndex: session.pageIndex,
                            isDark: theme == .dark,
                            tint: .accentColor
                        ) {
                            withAnimation { proxy.scrollTo(session.pageIndex, anchor: .center) }
                        }
                        .padding(.trailing, ChapterTOCCurrentChapterPill.trailingInset)
                        .padding(.bottom, ChapterTOCCurrentChapterPill.bottomInset)
                        .transition(ChapterTOCCurrentChapterPill.transition)
                    }
                }
                .onAppear { proxy.scrollTo(session.pageIndex, anchor: .center) }
            }
        }
        .chapterTOCPanel(palette)
    }

    private func row(_ index: Int) -> some View {
        let isCurrent = index == session.pageIndex
        let isLast = session.totalPages.map { index == $0 - 1 } ?? false
        let enabled = session.canOpen(pageIndex: index)
        return Button {
            onSelect(index)
        } label: {
            HStack(spacing: 8) {
                Text("Trang \(index + 1)")
                    .font(.system(size: 16, weight: isCurrent ? .semibold : .regular))
                    .foregroundColor(isCurrent ? .accentColor : palette.text)
                if isLast {
                    Text("cuối")
                        .font(.caption)
                        .foregroundColor(palette.secondaryText)
                }
                Spacer(minLength: 0)
                if isCurrent {
                    Text("đang đọc")
                        .font(.caption)
                        .foregroundColor(.accentColor)
                }
            }
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .frame(height: 46)
            .background(isCurrent ? palette.currentRowFill : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }

    private var moreRow: some View {
        Text("Còn trang sau — cuộn tới cuối chủ đề để tải tiếp")
            .font(.footnote)
            .foregroundColor(palette.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .frame(height: 46)
    }

    private func rowVisibility(_ index: Int, visible: Bool) {
        if visible { visibleRows.appeared(index) } else { visibleRows.disappeared(index) }
        guard index == session.pageIndex || visible == false else { return }
        visibleRows.scheduleCheck(index: session.pageIndex) { isVisible in
            withAnimation(ChapterTOCCurrentChapterPill.animation) { showsCurrentPill = !isVisible }
        }
    }
}
