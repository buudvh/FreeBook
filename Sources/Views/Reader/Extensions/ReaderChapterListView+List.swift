import SwiftUI

/// Phần danh sách chương của `ReaderChapterListView`: `List`, cuộn tới chương hiện tại và nạp trang khi
/// hàng xuất hiện. Tên chương do worker trang (`BackgroundPagingWorker`) chọn sẵn (bản lưu / dịch sống / gốc).
/// Góc dưới trái có viên "về chương đang đọc" (`ChapterTOCCurrentChapterPill`, 2026-12-10; sang trái 1.3.1371), góc dưới
/// phải cột ⤒ ⤓ (`tocJumpButtons`) — `List` chừa lề dưới để hàng cuối cuộn lên khỏi chúng. Viên chỉ hiện khi hàng chương đang đọc đã cuộn khuất (1.3.1267, `ChapterTOCVisibleRows`:
/// hàng báo hiện / khuất, cả danh sách đủ lẫn kết quả tìm); hiện / ẩn tức thì qua `ChapterTOCCurrentChapterPillSlot`
/// (1.3.1285 — không dựng lại `List`).
///
/// Tách khỏi `ReaderChapterListView.swift` vì file đó đã vượt baseline dòng của
/// `check_architecture.py` nên chỉ được giảm, mà 1.3.334 còn thêm nút tải từng chương vào **cả hai**
/// chỗ dựng hàng (danh sách phân trang và kết quả tìm kiếm).
extension ReaderChapterListView {

    internal var chapterList: some View {
        ScrollViewReader { proxy in
            ZStack {
                List {
                    // Truyện chữ không có dòng tiêu đề nhóm (chỉ comic/video gắn `isSection`) ⇒ số = index logic + 1,
                    // giữ nguyên khi tìm hay đảo thứ tự; cột rộng theo số chương lớn nhất, tính một lần cho cả danh sách.
                    let ordinalDigits = showsChapterOrdinal ? ChapterOrdinalNumbering(chapterCount: store.totalCount).digits : 0
                    if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        // Đúng MỘT hàng cho mỗi phần tử (không bọc `if let`): hàng tuỳ chọn buộc `List`
                        // dựng closure của mọi chương để đếm hàng. Index logic tính như `store.item(at:)`,
                        // từ cùng `total`/thứ tự đã chụp cho range nên luôn hợp lệ.
                        // Danh tính hàng = **vị trí hiển thị** (id của `ForEach`), và chỉ một danh tính: không gắn thêm
                        // `.id(chỉ số chương)` — `scrollTo` của `List` tra theo id của `ForEach`, nên trước đây xếp giảm
                        // dần thì viên "về chương đang đọc" rơi vào hàng đối xứng. Cuộn tới `ChapterRowItem.id`.
                        // Đừng đổi id sang chỉ số chương: mỗi lần ↓↑ `List` phải so lệch cả nghìn id trên main.
                        let total = store.totalCount
                        let ascending = store.isAscending
                        ForEach(0..<total, id: \.self) { displayPosition in
                            let logicalIndex = ascending ? displayPosition : (total - 1 - displayPosition)
                            chapterRow(at: displayPosition, logicalIndex: logicalIndex, ordinalDigits: ordinalDigits)
                                .onAppear {
                                    trackRowVisibility(displayPosition, appeared: true)
                                    guard !isPositioningInitialChapter else {
                                        return
                                    }
                                    scheduleVisiblePageWork(displayPosition: displayPosition)
                                }
                                .onDisappear { trackRowVisibility(displayPosition, appeared: false) }
                        }
                    } else {
                        // Id của `ForEach` = `item.id` (vị trí hiển thị) — cùng không gian với danh sách đủ ở trên.
                        ForEach(store.searchResults) { item in
                            chapterRow(at: item.id, logicalIndex: item.index, ordinalDigits: ordinalDigits)
                                .onAppear { trackRowVisibility(item.id, appeared: true) }
                                .onDisappear { trackRowVisibility(item.id, appeared: false) }
                        }
                    }
                }
                .listStyle(.plain)
                // Nằm trong panel Mục lục: nền trong suốt để thấy nền panel (hàng tự đặt nền + màu vạch).
                .scrollContentBackground(.hidden)
                .contentMargins(.bottom, ChapterTOCJumpButtons.bottomContentInset, for: .scrollContent)

                if store.isSearching {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    ProgressView()
                        .tint(theme.textColor)
                }
            }
            .overlay(alignment: .bottomLeading) {
                ChapterTOCCurrentChapterPillSlot(rows: visibleRows, isEnabled: store.totalCount > 0) {
                    ChapterTOCCurrentChapterPill(
                        title: currentChapterTitle,
                        chapterIndex: currentChapterIndex,
                        isDark: theme == .dark,
                        tint: tocPalette.title,
                        action: { jumpToCurrentChapterFromPill(proxy: proxy) },
                        edge: .leading
                    )
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if store.totalCount > 0 {
                    tocJumpButtons(proxy: proxy)
                }
            }
            .onChange(of: searchQuery) { _, newValue in
                store.performSearch(query: newValue)
            }
            .onAppear {
                scrollToCurrentChapter(proxy: proxy, reason: "mở")
                // Bối cảnh cho log đo main kẹt (1.3.965): dòng `🐢 [MainHang]` ghi kèm "mục lục Reader" khi đang mở.
                MainThreadHangMonitor.shared.noteScreen("mục lục Reader", visible: true)
                AppLogger.shared.log("📑 [ReaderTOC] Mở mục lục (\(store.totalCount) chương)")
            }
            .onDisappear {
                MainThreadHangMonitor.shared.noteScreen("mục lục Reader", visible: false)
                AppLogger.shared.log("📑 [ReaderTOC] Đóng mục lục")
            }
            .onChange(of: isPresented) { _, presented in
                if presented {
                    scrollToCurrentChapter(proxy: proxy, reason: "mở lại")
                }
            }
            .onChange(of: currentChapterIndex) { _, _ in
                if isPresented {
                    scrollToCurrentChapter(proxy: proxy, reason: "đổi chương")
                }
            }
            // Viên đếm hàng theo vị trí: ↓↑ hay mục lục đổi số chương ⇒ chương đang đọc sang vị trí khác mà các ô đang hiện
            // không báo lại ⇒ tự kiểm lại.
            .onChange(of: store.isAscending) { _, _ in scheduleCurrentRowCheck() }
            .onChange(of: store.totalCount) { _, _ in scheduleCurrentRowCheck() }
            .onChange(of: isTranslationEnabled) { _, newValue in
                store.updateTranslation(
                    isTranslationEnabled: newValue,
                    shouldConvertTraditionalToSimplified: shouldConvertTraditionalToSimplified
                )
            }
            .onChange(of: shouldConvertTraditionalToSimplified) { _, newValue in
                store.updateTranslation(
                    isTranslationEnabled: isTranslationEnabled,
                    shouldConvertTraditionalToSimplified: newValue
                )
            }
        }
    }

    private func chapterRow(at displayPosition: Int, logicalIndex: Int, ordinalDigits: Int) -> some View {
        let chapter = store.rowState(at: displayPosition)
        return ReaderChapterRowView(
            chapter: chapter,
            isCurrent: logicalIndex == currentChapterIndex,
            isRead: logicalIndex < currentChapterIndex,
            displayTitle: displayTitle(for: chapter),
            theme: theme,
            isDownloading: downloadingChapterIndices.contains(logicalIndex),
            ordinal: logicalIndex + 1,
            ordinalDigits: ordinalDigits,
            onSelect: {
                onSelectChapter(logicalIndex)
                onClose()
            },
            onDownload: canDownloadChapters ? { downloadChapter(chapter) } : nil,
            isBookmarked: showsAnnotationTabs && BookAnnotationRepository.shared.isBookmarked(bookId: bookId, chapterIndex: logicalIndex),
            noteCount: showsAnnotationTabs ? chapterNoteCount(logicalIndex) : 0
        )
    }

    /// Số ghi chú của một chương (tab Mục lục, 1.3.1040).
    private func chapterNoteCount(_ index: Int) -> Int {
        BookAnnotationRepository.shared.annotations(for: bookId).notes.reduce(0) { $0 + ($1.chapterIndex == index ? 1 : 0) }
    }

    /// `chapter.title` đã là tên hiển thị (worker chọn bản lưu / dịch sống / gốc theo công tắc + phồn→giản) — không dịch
    /// lớp thứ hai, không ghi `@State` trong `body`. Bộ dịch là tiện ích ⇒ bản tiện ích của chương (hoặc `title_trans`)
    /// khi đã có — `title(at:)` chỉ xếp chương **đang dựng hàng** vào lô kế tiếp (1.3.853); chưa có / lỗi ⇒ `chapter.title`.
    internal func displayTitle(for chapter: ReaderChapterRowState) -> String {
        guard !chapter.isPlaceholder else { return "Đang tải..." }
        return titleTranslations?.title(at: chapter.index) ?? chapter.title
    }

    /// Cuộn chương đang đọc vào giữa. Đích là **vị trí hiển thị** (`ChapterRowItem.id` = id của `ForEach`), không phải
    /// chỉ số chương — hai số chỉ trùng khi xếp tăng dần.
    internal func scrollToCurrentChapter(proxy: ScrollViewProxy, reason: String) {
        guard isPresented else { return }
        Task {
            let target = currentChapterIndex
            let displayPosition = await store.jumpToChapter(index: target)
            if let item = store.item(at: displayPosition) {
                AppLogger.shared.log(
                    "📑 [ReaderTOC] Cuộn tới chương đang đọc (\(reason)): chương \(item.index + 1) · vị trí \(item.id + 1)/\(store.totalCount) · \(store.isAscending ? "tăng" : "giảm") dần · đích \(target + 1)"
                )
                proxy.scrollTo(item.id, anchor: .center)
            }
            isPositioningInitialChapter = false
            // Viên "về chương đang đọc": kiểm lại sau khi cú cuộn xong (nạp trang có thể lâu) — lỡ hàng chưa báo hiện.
            scheduleCurrentRowCheck(delay: 0.3)
        }
    }

    /// Chạm viên "về chương đang đọc": đang lọc theo ô tìm ⇒ xoá chữ tìm (danh sách về mục lục đủ) rồi mới cuộn — chờ
    /// một nhịp để `List` dựng lại các hàng của mục lục đủ trước khi `scrollTo`, như `TTSQuickChapterList.scrollToPlaying`.
    internal func jumpToCurrentChapterFromPill(proxy: ScrollViewProxy) {
        AppLogger.shared.log("📑 [ReaderTOC] Viên về chương đang đọc (chương \(currentChapterIndex + 1))")
        guard !searchQuery.isEmpty else {
            scrollToCurrentChapter(proxy: proxy, reason: "viên")
            return
        }
        searchQuery = ""
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            scrollToCurrentChapter(proxy: proxy, reason: "viên, xoá tìm")
        }
    }

    /// Vị trí hiển thị của chương đang đọc (cùng phép tính với `store.jumpToChapter`) — khoá của `visibleRows`.
    internal var currentDisplayPosition: Int {
        store.isAscending ? currentChapterIndex : (store.totalCount - 1 - currentChapterIndex)
    }

    /// Hàng ở vị trí `displayPosition` hiện ra / khuất đi: ghi vào bộ đếm; là hàng chương đang đọc ⇒ hẹn kiểm lại viên.
    /// Đếm theo **vị trí** (= id hàng của `ForEach`): ↓↑ không dựng lại hàng nên hàng không báo lại — đếm theo chỉ số chương
    /// thì bộ đếm còn giữ chương cũ của các ô đang hiện. Đổi thứ tự / số chương ⇒ kiểm lại (`onChange` ở `chapterList`).
    internal func trackRowVisibility(_ displayPosition: Int, appeared: Bool) {
        if appeared { visibleRows.appeared(displayPosition) } else { visibleRows.disappeared(displayPosition) }
        guard displayPosition == currentDisplayPosition else { return }
        scheduleCurrentRowCheck()
    }

    /// Hẹn tính lại "hàng chương đang đọc còn hiện" (gộp trong `delay`); đổi thì viên hiện / ẩn tức thì, không hiệu ứng.
    internal func scheduleCurrentRowCheck(delay: TimeInterval = 0.15) {
        visibleRows.scheduleCheck(index: currentDisplayPosition, delay: delay)
    }

    internal func scheduleVisiblePageWork(displayPosition: Int) {
        deferredVisiblePageTask?.cancel()
        deferredVisiblePageTask = Task {
            try? await Task.sleep(nanoseconds: 90_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                store.loadVisiblePageIfNeeded(displayPosition: displayPosition)
                store.prefetchAround(displayPosition: displayPosition)
            }
        }
    }
}
