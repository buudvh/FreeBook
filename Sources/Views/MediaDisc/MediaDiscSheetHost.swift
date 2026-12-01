import SwiftUI

/// Chỗ giữ **sheet điều khiển nhanh** của đĩa nghe (1.3.812, tách từ `MediaDiscContentView` của 1.3.808): một view 1×1 trong
/// cửa sổ riêng của đĩa (`MediaDiscContainerViewController`), luôn hiện, không nhận chạm. Nửa viên đĩa xin mở qua
/// `MediaDiscWindowManager.presentQuickControls()` (`presentRequestToken`) ⇒ một chỗ giữ sheet duy nhất,
/// sheet luôn ở cửa sổ của đĩa (không đụng màn đang trình bày của cửa sổ chính).
///
/// Sheet theo nguồn: nhạc `AudioQuickControlSheet`, TTS `TTSQuickControlSheet`. Chạm khối đầu sheet (bìa + tên):
/// - Nhạc ⇒ đóng sheet **rồi** mở màn nghe ở trang Đĩa (`AudioPlayerPresenter.reopen(at:)` trong `onDismiss`); Danh sách /
///   Lời cũng vậy, ở trang tương ứng.
/// - TTS ⇒ đóng sheet rồi mở chương đang đọc: Reader của truyện đó đang mở ⇒ chỉ về chương / đoạn đang đọc
///   (`navigateReaderToPlayingChapter`, không đổi tab); chưa mở ⇒ đường "mở chương đang đọc" sẵn có
///   (`openCurrentlyPlayingReader`). Chạm câu đang đọc cũng vậy. Chọn chương ở Mục lục của sheet (2026-12-01) ⇒ cùng
///   đường nhưng tới **đầu chương vừa chọn** — gửi kèm `chapterIndex` / `paragraphIndex` 0 vì lúc đó TTS có thể còn đang
///   tải chương (`playingChapterIndex` còn chương cũ); `ShelfView` đọc hai khoá này nếu có.
///
/// Nguồn đổi / hết hoặc manager xin đóng (`closeSheetsToken`) ⇒ sheet **đóng** chứ không bị gỡ ngang.
struct MediaDiscSheetHost: View {
    @ObservedObject private var manager = MediaDiscWindowManager.shared
    @State private var openSheet: MediaDiscKind?
    /// Việc làm sau khi sheet đóng xong (trình bày từ sheet đang đóng thì UIKit đóng luôn màn mới).
    @State private var pendingAudioPage: AudioPlayerPage?
    @State private var pendingOpensReader = false
    /// Chương vừa chọn ở Mục lục của sheet TTS; `nil` = chỗ đang đọc.
    @State private var pendingReaderChapter: Int?

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            // Sheet đo trước (1.3.1193): đo nội dung rồi mới trình bày ⇒ trượt lên đúng chiều cao ngay lần đầu.
            .premeasuredSheet(
                item: $openSheet,
                key: { $0 == .music ? "Sheet nghe nhạc" : "Sheet nghe truyện" },
                onDismiss: sheetDidDismiss,
                background: { DrawerGlassSheetBackground() },
                content: { kind in withModelContainer(sheetContent(for: kind)) }
            )
            .onChange(of: manager.presentRequestToken) { _, _ in
                openQuickControls()
            }
            .onChange(of: manager.kind) { _, newKind in
                guard let shown = openSheet, shown != newKind else { return }
                closeSheet()
            }
            .onChange(of: manager.closeSheetsToken) { _, _ in
                guard openSheet != nil else { return }
                closeSheet()
            }
    }

    @ViewBuilder
    private func sheetContent(for kind: MediaDiscKind) -> some View {
        switch kind {
        case .music:
            AudioQuickControlSheet(
                onOpenScreen: { page in
                    pendingAudioPage = page
                    openSheet = nil
                },
                onStop: stopMusic
            )
        case .tts:
            TTSQuickControlSheet(
                onOpenReader: { requestReader(chapter: nil) },
                onOpenChapter: { index in requestReader(chapter: index) },
                onStop: stopReading
            )
        }
    }

    /// Sheet đo trước là `UIHostingController` riêng ⇒ không thừa hưởng `modelContainer` của host
    /// (`MediaDiscContainerViewController.makeHost`) — gắn lại.
    @ViewBuilder
    private func withModelContainer<Content: View>(_ content: Content) -> some View {
        if let container = manager.modelContainer {
            content.modelContainer(container)
        } else {
            content
        }
    }

    // MARK: - Hành động

    private func openQuickControls() {
        guard openSheet == nil, let kind = manager.kind else { return }
        AppLogger.shared.log("💿 [MediaDisc] Mở sheet điều khiển nhanh: \(kind.rawValue)")
        pendingAudioPage = nil
        pendingOpensReader = false
        pendingReaderChapter = nil
        openSheet = kind
    }

    private func closeSheet() {
        pendingAudioPage = nil
        pendingOpensReader = false
        pendingReaderChapter = nil
        openSheet = nil
    }

    /// Sheet TTS xin mở Reader: đóng sheet, `sheetDidDismiss` mới mở (`chapter` = chương vừa chọn ở Mục lục).
    private func requestReader(chapter: Int?) {
        pendingOpensReader = true
        pendingReaderChapter = chapter
        openSheet = nil
    }

    /// "Dừng" của sheet nhạc: đóng sheet và dừng hẳn trình nghe (đĩa thu lại theo nguồn).
    private func stopMusic() {
        AppLogger.shared.log("💿 [MediaDisc] Tắt nhạc từ sheet điều khiển")
        closeSheet()
        AudioMiniPlayerState.shared.onStop?()
    }

    /// "Dừng" của sheet nghe truyện: đóng sheet rồi dừng hẳn TTS.
    private func stopReading() {
        AppLogger.shared.log("💿 [MediaDisc] Tắt đọc từ sheet điều khiển")
        closeSheet()
        TTSManager.shared.stop()
    }

    private func sheetDidDismiss() {
        if let page = pendingAudioPage {
            pendingAudioPage = nil
            guard AudioMiniPlayerState.shared.isActive else { return }
            AppLogger.shared.log("💿 [MediaDisc] Mở màn nghe từ sheet điều khiển (trang \(page))")
            AudioPlayerPresenter.reopen(at: page)
        } else if pendingOpensReader {
            pendingOpensReader = false
            let chapter = pendingReaderChapter
            pendingReaderChapter = nil
            openPlayingChapter(chapter: chapter)
        }
    }

    /// Mở chương TTS đang đọc. Reader của truyện đó đang mở ⇒ chỉ đưa Reader về chương / đoạn đang đọc (cùng thông báo mà
    /// `ShelfView` gửi) — không qua `openCurrentlyPlayingReader` vì kênh đó còn chuyển về tab Kệ Sách. `chapter` (chọn ở Mục
    /// lục) ⇒ tới đầu chương đó thay cho chỗ TTS đang đọc (TTS có thể chưa chuyển xong).
    private func openPlayingChapter(chapter: Int?) {
        let tts = TTSManager.shared
        let bookId = tts.playingBookId
        guard !bookId.isEmpty else { return }
        let chapterIndex = chapter ?? tts.playingChapterIndex
        let paragraphIndex = chapter == nil ? tts.currentParentParagraphIndex : 0
        let place = chapter == nil ? "chương đang đọc" : "đầu chương vừa chọn (\(chapterIndex + 1))"
        if ReaderView.activeBookId == bookId {
            AppLogger.shared.log("💿 [MediaDisc] Reader đang mở ⇒ về \(place)")
            NotificationCenter.default.post(
                name: NSNotification.Name("navigateReaderToPlayingChapter"),
                object: nil,
                userInfo: [
                    "bookId": bookId,
                    "chapterIndex": chapterIndex,
                    "paragraphIndex": paragraphIndex
                ]
            )
        } else {
            AppLogger.shared.log("💿 [MediaDisc] Mở Reader ở \(place)")
            NotificationCenter.default.post(
                name: NSNotification.Name("openCurrentlyPlayingReader"),
                object: nil,
                userInfo: chapter == nil ? nil : ["chapterIndex": chapterIndex, "paragraphIndex": paragraphIndex]
            )
        }
    }
}
