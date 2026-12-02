import SwiftUI

/// Trình bày popup **chọn nơi lưu** giữa màn (`SaveChoicePopup`, 1.3.1210) — cùng cơ chế `DataImportModePopupModifier`:
/// `fullScreenCover` nền trong, mở / đóng không hiệu ứng trượt (thẻ tự hiện mờ dần), cover phủ cả header nên lớp tối che
/// hết. `onConfirm(id)` chạy **sau khi** cover đóng hẳn (`onDismiss`) — chỗ gọi lưu rồi đóng sheet của mình ngay trong đó
/// được. Chạm ra ngoài thẻ ⇒ đóng, không gọi `onConfirm`; `isPresented` tự về `false` ở mọi đường đóng.
///
/// Gắn ở **gốc** `body` của màn (không trong hàng con) — trình bày từ sâu trong cây view của một sheet bị iOS 26 dựng lại
/// (`ui-conventions.md` › "Sheet con trình bày từ gốc sheet ngoài").
///
/// ```swift
/// .saveChoicePopup(isPresented: $askSave, title: "Lưu thay thế TTS", message: "\(pattern) ⇒ \(replacement)",
///                  choices: [.init(id: "book", title: "Riêng truyện này", detail: "…"), …], initialID: "book") { id in … }
/// ```
struct SaveChoicePopupModifier: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String
    let messageSystemImage: String
    let choices: [SaveChoicePopup.Choice]
    let initialID: String?
    let confirmTitle: String
    let confirmSystemImage: String
    let onConfirm: (String) -> Void

    @State private var coverShown = false
    /// Lựa chọn đã bấm nút cuối — chờ cover đóng hẳn mới giao cho chỗ gọi.
    @State private var confirmedID: String?

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, shown in
                guard shown != coverShown else { return }
                if shown { confirmedID = nil }
                Self.withoutAnimation { coverShown = shown }
            }
            .fullScreenCover(isPresented: $coverShown, onDismiss: handleDismiss) {
                SaveChoicePopup(
                    title: title,
                    message: message,
                    messageSystemImage: messageSystemImage,
                    choices: choices,
                    initialID: initialID,
                    confirmTitle: confirmTitle,
                    confirmSystemImage: confirmSystemImage,
                    onConfirm: { id in
                        confirmedID = id
                        close()
                    },
                    onCancel: close
                )
                .presentationBackground(.clear)
            }
    }

    private func close() {
        Self.withoutAnimation { coverShown = false }
    }

    private func handleDismiss() {
        if isPresented { isPresented = false }
        guard let id = confirmedID else { return }
        confirmedID = nil
        onConfirm(id)
    }

    private static func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

extension View {
    /// Popup giữa màn chọn nơi lưu rồi bấm nút cuối (mặc định "Lưu") — xem `SaveChoicePopupModifier`. `onConfirm(id)` chạy
    /// sau khi popup đóng hẳn.
    func saveChoicePopup(
        isPresented: Binding<Bool>,
        title: String,
        message: String,
        messageSystemImage: String = "arrow.right.circle",
        choices: [SaveChoicePopup.Choice],
        initialID: String? = nil,
        confirmTitle: String = "Lưu",
        confirmSystemImage: String = "checkmark",
        onConfirm: @escaping (String) -> Void
    ) -> some View {
        modifier(SaveChoicePopupModifier(
            isPresented: isPresented,
            title: title,
            message: message,
            messageSystemImage: messageSystemImage,
            choices: choices,
            initialID: initialID,
            confirmTitle: confirmTitle,
            confirmSystemImage: confirmSystemImage,
            onConfirm: onConfirm
        ))
    }
}
