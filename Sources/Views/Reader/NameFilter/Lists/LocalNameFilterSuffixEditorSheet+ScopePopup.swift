import SwiftUI

/// Hộp **chọn nơi lưu** của màn Thêm tiền tố / hậu tố mở từ một truyện (1.3.1188 — xem doc của
/// `LocalNameFilterSuffixEditorSheet` và `LocalNameFilterAffixScopePopup`). Tách file để màn chính dưới 400 dòng.
extension LocalNameFilterSuffixEditorSheet {
    /// Thêm mới khi mở từ một truyện ⇒ hỏi nơi lưu bằng hộp lúc bấm Thêm (không có cụm R | C).
    var asksScopeOnSave: Bool { original == nil && bookId != nil }

    /// Lỗi khi thêm chữ `key` vào từng phạm vi (`nil` = nhận).
    static func scopeErrors(
        key: String,
        store: LocalNameFilterAffixListStore,
        bookId: String
    ) -> (book: String?, common: String?) {
        (store.keyError(key, scope: .book, bookId: bookId, original: nil),
         store.keyError(key, scope: .common, bookId: bookId, original: nil))
    }

    func askScope(key: String, meaning: String) {
        // Thả bàn phím trước khi hộp phủ lên; ghi là người dùng tắt để bộ giữ focus của ô nghĩa không focus lại.
        KeyboardDismissGesture.shared.noteUserDismiss("hộp chọn nơi lưu \(flavor.lowercasedNoun)")
        hideKeyboard()
        AppLogger.shared.log("🧩 [LọcName] Thêm \(flavor.lowercasedNoun) \(key) ⇒ hỏi nơi lưu")
        pendingAdd = PendingAdd(key: key, meaning: meaning)
    }

    @ViewBuilder
    func scopePopup(for pending: PendingAdd) -> some View {
        let errors = bookId.map { Self.scopeErrors(key: pending.key, store: flavor.store, bookId: $0) }
        LocalNameFilterAffixScopePopup(
            title: "Lưu \(flavor.lowercasedNoun) \(pending.key)",
            subtitle: "\(pending.meaning) · \(LocalNameFilterSuffixRow.kindLabel(kind))",
            bookError: errors?.book,
            commonError: errors?.common,
            onChoose: { chosen in confirmAdd(pending, scope: chosen) },
            onCancel: { pendingAdd = nil }
        )
    }

    private func confirmAdd(_ pending: PendingAdd, scope chosen: Scope) {
        pendingAdd = nil
        let request = SaveRequest(key: pending.key, meaning: pending.meaning, kind: kind, position: position,
                                  scope: chosen, original: nil)
        AppLogger.shared.log("🧩 [LọcName] Thêm \(flavor.lowercasedNoun) \(pending.key) ⇒ "
            + (chosen == .book ? "riêng truyện" : "chung"))
        if let error = onSave(request) {
            ToastManager.shared.show(message: error, type: .error)
        } else {
            sheetActions.close(fallback: dismiss)
        }
    }
}
