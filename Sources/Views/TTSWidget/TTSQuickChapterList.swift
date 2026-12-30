import SwiftUI
import UIKit

/// Danh sách chương của sheet Mục lục TTS (`TTSQuickChapterListSheet`, mở từ nút "Mục lục" của sheet nghe mini).
///
/// - Ô tìm + nút đảo thứ tự ⇅ thế chỗ kính lúp ở ô tìm của sheet (2026-12-05 ô tìm luôn hiện — trước đó ẩn, mở bằng nút
///   kính 🔍 nổi góc dưới phải; 1.3.1376 ⇅ vào ô tìm như mục lục Reader): sheet giữ chữ tìm + thứ tự, danh sách nhận
///   `searchQuery` / `isAscending`.
/// - Cột số thứ tự như các mục lục khác (`ChapterOrdinalLabel`, công tắc `ChapterOrdinalNumbering.showsOrdinalKey`):
///   `chaptersQueue` là mục lục đủ theo thứ tự gốc (chỉ số = vị trí) ⇒ số = `index + 1`, giữ nguyên khi đang lọc hay đảo
///   thứ tự. Bề rộng cột tính một lần cho cả danh sách, không trong từng hàng.
/// - Lọc giống ô tìm mục lục Reader: `ChapterTitleSearchMatcher` trên tên đang hiển thị (bản dịch nếu phiên TTS bật
///   dịch) và tên gốc; chờ 250 ms sau phím cuối, chạy ngoài main (dịch cả mục lục), phím mới huỷ lượt cũ. Đảo thứ tự làm
///   **sau** khi lọc; đổi thứ tự / xoá chữ tìm ⇒ cuộn lại tới chương đang phát.
/// - Chương đang phát chỉ đổi màu nền + chữ đậm, không có chip hay icon.
/// - `List` (ô tái dùng) chứ không `ScrollView` + `LazyVStack` (1.3.1053, anh Bửu: mở mục lục từ sheet nghe mini hơi đơ
///   khi truyện nhiều chương): cuộn tới chương đang phát lúc mở, `LazyVStack` phải dựng + đo **mọi** hàng phía trước
///   (mỗi hàng còn dịch tên chương) trên main — đang nghe chương 2000 là 2000 hàng một lượt; `List` nhảy bằng chiều cao
///   ước lượng như mục lục Reader. Không observe `TTSManager` (`TTSChapterListReader` do sheet giữ).
/// - Hàng là struct riêng (`ChapterRow`), **không** gắn `.id` (1.3.1057, anh Bửu: bản 1.3.1053 hiện danh sách quá chậm):
///   `List` duyệt closure của `ForEach` cho mọi chương để lấy danh tính hàng — bản 1.3.1053 dịch tên chương ngay trong
///   closure + `.id(chapter.index)` ⇒ dịch cả N tên trên main trước khung đầu. Nay closure chỉ dựng struct, tên dịch trong
///   `body` của hàng (chỉ ô đang hiện); `scrollTo` dùng id của `ForEach`.
/// - Góc dưới trái có viên "về chương đang nghe" (`ChapterTOCCurrentChapterPill`, 2026-12-10, anh Bửu duyệt mockup;
///   sang trái + cột ⤒ ⤓ góc phải 1.3.1400 giống mục lục Reader, anh Bửu duyệt mockup 21/12/2026): tên chương đang
///   phát, chạm ⇒ xoá chữ tìm (`onClearSearch`) rồi cuộn tới chương đó — chỉ cuộn, không đổi chương. Cột
///   `ChapterTOCJumpButtons` góc dưới phải cuộn đầu / cuối **theo thứ tự đang hiện** (đang tìm ⇒ đầu / cuối kết quả,
///   đảo thứ tự ⇒ đầu / cuối của thứ tự đó). `List` chừa lề dưới để hàng cuối cuộn lên khỏi viên và cột. Viên chỉ
///   hiện khi hàng chương đang phát đã cuộn khuất (1.3.1267, `ChapterTOCVisibleRows`); TTS sang chương mới lúc sheet
///   đang mở ⇒ tính lại. Hiện / ẩn tức thì qua `ChapterTOCCurrentChapterPillSlot` (1.3.1285 — không dựng lại `List`).
/// - Chạm một chương ⇒ TTS chuyển sang chương đó (`jumpToChapter`) rồi báo `onSelect` (sheet nghe đóng các sheet và đưa
///   Reader tới đầu chương đó — anh Bửu 2026-12-01: "chọn chương trong mục lục của sheet cũng nhảy tới phần đang đọc trong
///   reader").
struct TTSQuickChapterList: View {
    /// Danh sách chương + chương đang phát của phiên — không theo nhịp đọc từng câu.
    @ObservedObject var reader: TTSChapterListReader
    /// Chữ trong ô tìm của sheet (chưa cắt khoảng trắng).
    let searchQuery: String
    let isAscending: Bool
    /// Chương vừa chọn (sau khi đã gọi `jumpToChapter`).
    let onSelect: (Int) -> Void
    /// Xoá chữ trong ô tìm của sheet (viên "về chương đang nghe").
    var onClearSearch: () -> Void = {}

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(ChapterOrdinalNumbering.showsOrdinalKey)
    private var showsChapterOrdinal = ChapterOrdinalNumbering.showsOrdinalDefault
    /// `nil` = không lọc (hiện cả mục lục).
    @State private var filteredChapters: [TTSChapterInfo]? = nil
    @State private var searchTask: Task<Void, Never>? = nil
    /// Tăng để cuộn lại tới chương đang phát (xoá chữ tìm, đảo thứ tự).
    @State private var scrollToPlayingRequest = 0
    /// Hàng đang hiện + hàng chương đang phát có đang hiện không (viên "về chương đang nghe"). Cờ chỉ chỗ đặt viên đọc
    /// (1.3.1285) ⇒ viên hiện / ẩn không dựng lại danh sách.
    @State private var visibleRows = ChapterTOCVisibleRows()

    private static let rowFont = ChapterOrdinalLabel.compactRowFont
    /// Hai thẻ cách nhau 8 (4 + 4) như `LazyVStack(spacing: 8)` cũ; lề ngang 16.
    private static let rowInsets = EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16)
    /// Tên màn cho dòng `🐢 [MainHang]` (`MainThreadHangMonitor.noteScreen`).
    private static let hangScreenName = "mục lục TTS mini"

    var body: some View {
        chapterList
            .onChange(of: searchQuery) { _, newValue in
                scheduleFilter(newValue)
            }
            .onChange(of: isAscending) { _, _ in
                scrollToPlayingRequest += 1
            }
            .onChange(of: reader.chapters.count) { _, _ in
                // Mục lục làm mới khi đang lọc ⇒ lọc lại trên bản mới.
                if filteredChapters != nil { scheduleFilter(searchQuery) }
            }
            .onAppear {
                // Bối cảnh cho log đo main kẹt (khuôn mục lục Reader): dòng `🐢 [MainHang]` ghi kèm tên màn này khi đang mở.
                MainThreadHangMonitor.shared.noteScreen(Self.hangScreenName, visible: true)
                AppLogger.shared.log("📑 [TTSTOC] Mở mục lục sheet nghe (\(reader.chapters.count) chương, đang nghe chương \(reader.playingChapterIndex + 1))")
            }
            .onDisappear {
                searchTask?.cancel()
                MainThreadHangMonitor.shared.noteScreen(Self.hangScreenName, visible: false)
                AppLogger.shared.log("📑 [TTSTOC] Đóng mục lục sheet nghe")
            }
    }

    private var chapterList: some View {
        let chapters = reader.chapters
        let filtered = filteredChapters ?? chapters
        let rows = isAscending ? filtered : Array(filtered.reversed())
        // Bề rộng cột số theo số lớn nhất của mục lục đủ (không theo kết quả lọc) ⇒ tên không nhảy ngang khi gõ.
        let ordinalDigits = showsChapterOrdinal
            ? ChapterOrdinalNumbering(chapterCount: max(chapters.count, (chapters.last?.index ?? -1) + 1)).digits
            : 0
        let playingIndex = reader.playingChapterIndex
        return ScrollViewReader { proxy in
            List {
                // Closure chỉ dựng struct hàng (không dịch tên, không `.id`): `List` duyệt closure của **mọi** chương để
                // lấy danh tính hàng ⇒ việc nặng ở đây nhân N lần trước khung đầu (1.3.1057). `scrollTo` dùng id của
                // `ForEach` (`\.index`).
                ForEach(rows, id: \.index) { chapter in
                    ChapterRow(chapter: chapter, isPlaying: chapter.index == playingIndex, ordinalDigits: ordinalDigits,
                               onSelect: onSelect)
                        .onAppear { trackRowVisibility(chapter.index, appeared: true) }
                        .onDisappear { trackRowVisibility(chapter.index, appeared: false) }
                        .listRowInsets(Self.rowInsets)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                if filteredChapters?.isEmpty == true {
                    Text("Không có chương nào khớp")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 24)
                        .listRowInsets(Self.rowInsets)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            // Nằm trong sheet kính: nền trong suốt, hàng tự vẽ thẻ. Lề trên / dưới 4 + 4 của hàng = 8 như bản cũ.
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 4, for: .scrollContent)
            // Lề dưới chừa chỗ cho viên "về chương đang nghe" + cột ⤒ ⤓ (cột cao hơn viên, như mục lục Reader).
            .contentMargins(.bottom, ChapterTOCJumpButtons.bottomContentInset, for: .scrollContent)
            .environment(\.defaultMinListRowHeight, 0)
            .scrollDismissesKeyboard(.immediately)
            .onAppear {
                scrollToPlaying(proxy)
                // Lỡ cú cuộn lúc mở không tới được chương đang phát ⇒ kiểm lại sau khi danh sách đã đứng yên.
                schedulePlayingRowCheck(delay: 0.6)
            }
            .onChange(of: scrollToPlayingRequest) { _, _ in scrollToPlaying(proxy) }
            .onChange(of: playingIndex) { _, _ in schedulePlayingRowCheck(delay: 0.4) }
            .overlay(alignment: .bottomLeading) {
                ChapterTOCCurrentChapterPillSlot(rows: visibleRows, isEnabled: playingIndex >= 0 && !chapters.isEmpty) {
                    PlayingChapterPill(chapter: Self.chapter(at: playingIndex, in: chapters), chapterIndex: playingIndex) {
                        AppLogger.shared.log("📑 [TTSTOC] Viên về chương đang nghe (chương \(playingIndex + 1))")
                        if !searchQuery.isEmpty { onClearSearch() }
                        scrollToPlayingRequest += 1
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !rows.isEmpty {
                    ChapterTOCJumpButtons(
                        isDark: colorScheme == .dark,
                        tint: .primary,
                        onTop: { scrollToEdge(top: true, rows: rows, proxy: proxy) },
                        onBottom: { scrollToEdge(top: false, rows: rows, proxy: proxy) }
                    )
                }
            }
        }
    }

    /// Hàng chương `index` hiện ra / khuất đi: ghi vào bộ đếm; là hàng chương đang phát ⇒ hẹn kiểm lại viên.
    private func trackRowVisibility(_ index: Int, appeared: Bool) {
        if appeared { visibleRows.appeared(index) } else { visibleRows.disappeared(index) }
        guard index == reader.playingChapterIndex else { return }
        schedulePlayingRowCheck()
    }

    /// Hẹn tính lại "hàng chương đang phát còn hiện" (gộp trong `delay`); đổi thì viên hiện / ẩn tức thì, không hiệu ứng.
    private func schedulePlayingRowCheck(delay: TimeInterval = 0.15) {
        visibleRows.scheduleCheck(index: reader.playingChapterIndex, delay: delay)
    }

    /// Chương có `index` trong mục lục của phiên — `chaptersQueue` thường có chỉ số = vị trí, lệch thì tìm tuần tự.
    private static func chapter(at index: Int, in chapters: [TTSChapterInfo]) -> TTSChapterInfo? {
        if chapters.indices.contains(index), chapters[index].index == index { return chapters[index] }
        return chapters.first { $0.index == index }
    }

    /// Viên "về chương đang nghe". Tên chương (dịch / phồn → giản theo phiên TTS) tính trong `body` của **viên** và đọc mốc
    /// dịch như hàng chương ⇒ đổi theo từ điển / rule mà danh sách không phải dựng lại.
    private struct PlayingChapterPill: View {
        let chapter: TTSChapterInfo?
        let chapterIndex: Int
        let action: () -> Void

        @Environment(\.colorScheme) private var colorScheme

        var body: some View {
            _ = TranslationDisplayRevision.shared.value
            let title = chapter.map { TTSManager.shared.displayTitle(for: $0) } ?? ""
            return ChapterTOCCurrentChapterPill(
                title: title,
                chapterIndex: chapterIndex,
                isDark: colorScheme == .dark,
                tint: .primary,
                action: action,
                edge: .leading
            )
        }
    }

    /// Một hàng chương. Tên chương (dịch / phồn → giản theo phiên TTS) tính trong `body` của **hàng** ⇒ chỉ ô đang hiện mới
    /// dịch — `TranslateUtils.chapterTitleCache` chỉ 1024 mục nên mục lục dài hơn không trông vào cache được.
    private struct ChapterRow: View {
        let chapter: TTSChapterInfo
        let isPlaying: Bool
        let ordinalDigits: Int
        let onSelect: (Int) -> Void

        var body: some View {
            // Tên đi qua từ điển / rule / cấu hình dịch ⇒ đọc mốc ở **hàng** để vẽ lại khi chúng đổi (đọc ở danh sách thì
            // hàng có đầu vào không đổi bỏ qua `body`, tên cũ nằm lại).
            _ = TranslationDisplayRevision.shared.value
            let rowFont = TTSQuickChapterList.rowFont
            return Button(action: {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                TTSManager.shared.jumpToChapter(at: chapter.index)
                onSelect(chapter.index)
            }) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    if ordinalDigits > 0 {
                        ChapterOrdinalLabel(
                            ordinal: chapter.index + 1,
                            digits: ordinalDigits,
                            palette: .system,
                            isCurrent: isPlaying,
                            isRead: false,
                            font: rowFont
                        )
                        .padding(.trailing, 8)
                    }
                    Text(TTSManager.shared.displayTitle(for: chapter))
                        .font(rowFont.weight(isPlaying ? .bold : .regular))
                        .foregroundStyle(isPlaying ? Color.primary : Color.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ChapterAccessIcon(access: chapter.access ?? .free)
                        .padding(.leading, 8)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(isPlaying ? Color.accentColor.opacity(0.18) : Color(uiColor: .secondarySystemGroupedBackground)))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(isPlaying ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    /// Cột ⤒ ⤓: cuộn tới hàng đầu / cuối **đang hiện** (`rows` đã lọc theo ô tìm, đúng thứ tự đang chọn — như mục lục
    /// Reader). Đích là id của `ForEach` (chỉ số chương).
    private func scrollToEdge(top: Bool, rows: [TTSChapterInfo], proxy: ScrollViewProxy) {
        guard let target = top ? rows.first : rows.last else { return }
        AppLogger.shared.log("📑 [TTSTOC] Nút \(top ? "lên đầu" : "xuống cuối") mục lục sheet nghe (chương \(target.index + 1)/\(rows.count) hàng đang hiện)")
        proxy.scrollTo(target.index, anchor: top ? .top : .bottom)
        schedulePlayingRowCheck(delay: 0.3)
    }

    private func scrollToPlaying(_ proxy: ScrollViewProxy) {
        let playingIndex = reader.playingChapterIndex
        guard playingIndex >= 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            proxy.scrollTo(playingIndex, anchor: .center)
        }
    }

    // MARK: - Tìm chương

    private func scheduleFilter(_ query: String) {
        searchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            if filteredChapters != nil {
                filteredChapters = nil
                scrollToPlayingRequest += 1
            }
            return
        }
        let chapters = reader.chapters
        let options = TTSManager.shared.sessionTextOptions
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let matched = await Self.matchingChapters(
                in: chapters,
                query: trimmed,
                options: options
            )
            guard !Task.isCancelled else { return }
            filteredChapters = matched
        }
    }

    /// `nonisolated async` ⇒ chạy ngoài main; huỷ theo task gọi. Tên hiển thị chọn **y như**
    /// `TTSManager.displayTitle(for:)` (cùng `sessionTextOptions`: phồn → giản cả khi tắt dịch, dịch sống khi phiên bật
    /// dịch) — sửa một bên thì sửa cả hai.
    nonisolated private static func matchingChapters(
        in chapters: [TTSChapterInfo],
        query: String,
        options: ChineseTextPipeline.Options
    ) async -> [TTSChapterInfo] {
        var matched: [TTSChapterInfo] = []
        for (offset, chapter) in chapters.enumerated() {
            if offset % 200 == 0, Task.isCancelled { return [] }
            let raw = chapter.title
            let display = ChineseTextPipeline.chapterTitle(raw, options)
            if ChapterTitleSearchMatcher.matches(query, anyOf: [display, raw]) {
                matched.append(chapter)
            }
        }
        return matched
    }
}
