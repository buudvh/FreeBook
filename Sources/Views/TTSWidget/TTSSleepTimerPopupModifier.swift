import SwiftUI

/// Trình bày popup **Hẹn giờ tắt** của TTS (`TTSSleepTimerPopup`) — cùng cơ chế `SaveChoicePopupModifier`:
/// `fullScreenCover` nền trong, mở / đóng không hiệu ứng trượt (thẻ tự hiện mờ dần), cover phủ cả sheet nghe nên lớp tối
/// che hết. `isPresented` tự về `false` ở mọi đường đóng (chạm ngoài thẻ, chọn mốc).
///
/// Gắn ở **gốc** `body` của sheet nghe mini (`TTSQuickControlSheet`) — trình bày từ sâu trong cây view của một sheet bị
/// iOS 26 dựng lại (`ui-conventions.md` › "Sheet con trình bày từ gốc sheet ngoài"). Sheet nghe nằm trong cửa sổ đĩa nghe:
/// đang trình bày thì `MediaDiscWindow` nhận chạm cả cửa sổ ⇒ chạm lớp tối phía trên sheet vẫn đóng được popup.
struct TTSSleepTimerPopupModifier: ViewModifier {
    @Binding var isPresented: Bool

    @State private var coverShown = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, shown in
                guard shown != coverShown else { return }
                Self.withoutAnimation { coverShown = shown }
            }
            .fullScreenCover(isPresented: $coverShown, onDismiss: handleDismiss) {
                TTSSleepTimerPopup(onClose: close)
                    .presentationBackground(.clear)
            }
    }

    private func close() {
        Self.withoutAnimation { coverShown = false }
    }

    private func handleDismiss() {
        if isPresented { isPresented = false }
    }

    private static func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

extension View {
    /// Popup giữa màn hẹn giờ tắt TTS — xem `TTSSleepTimerPopupModifier`.
    func ttsSleepTimerPopup(isPresented: Binding<Bool>) -> some View {
        modifier(TTSSleepTimerPopupModifier(isPresented: isPresented))
    }
}
