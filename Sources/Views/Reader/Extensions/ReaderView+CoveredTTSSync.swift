import SwiftUI

/// Reader đang bị sheet / màn của chính nó che thì **không** nhảy chương, cuộn theo TTS: mỗi lần ghi trạng thái là Reader vẽ
/// lại, SwiftUI dựng lại sheet đang mở ⇒ sheet lồng trong đó tự đóng (1.3.1445 với màn AI, nay cho mọi sheet). Đóng hết thì
/// đuổi kịp một lần: chương TTS mới nhất, rồi đoạn đang đọc.
@MainActor
extension ReaderView {
    /// Một sheet / màn phủ do Reader mở đang che Reader (không tính màn đẩy vào `NavigationStack`).
    internal var isReaderCovered: Bool {
        let hasSheet = showingSettings || showingChapterList || showingDefinitionSheet || showingJunkDeleteSheet
            || showingAddNghiTTSPhonemeSheet || showingAddTTSReplacementSheet
            || noteEditorRequest != nil || bookInfoRequest != nil
        let hasCover = showingAIFullScreen || showingBookDictionary || showingReaderSearch || showingLocalNameFilter
            || showingNameSource || showingBypassBrowser || bookInfoCoversReader
            || lookupRoute != nil || openingChapterErrorLink != nil
        return hasSheet || hasCover
    }

    /// Màn toàn màn kín hẳn có sửa từ điển / rule: dịch lại Reader cũng hoãn tới lúc đóng (`isAnySelectionOrOverlayActive`).
    internal var isReaderHiddenByCover: Bool {
        showingAIFullScreen || showingBookDictionary || showingLocalNameFilter || showingNameSource
    }

    internal func withCoveredTTSCatchUp<Base: View>(_ base: Base) -> some View {
        base.onChange(of: isReaderCovered) { _, covered in
            if !covered { catchUpWithTTSAfterCover() }
        }
    }

    /// Người dùng chọn chương / kết quả tìm trong màn vừa đóng thì `isAutoScrollDisabled` đã bật ⇒ hai hàm dưới tự bỏ qua. Có
    /// cú nhảy đang hoãn tới lúc màn đóng hẳn ⇒ cú nhảy đó thắng.
    private func catchUpWithTTSAfterCover() {
        guard pendingAIChapterJump == nil, pendingPlayingChapterJump == nil else {
            pendingTTSSyncChapterIndex = nil
            return
        }
        applyPendingTTSSyncChapterIfNeeded()
        scrollToTTSHighlightIfNeeded()
    }
}
