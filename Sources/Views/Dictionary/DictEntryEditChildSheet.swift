import SwiftUI

/// Một **sheet con** của màn Sửa từ (`DictEntryEditSheet`), trình bày từ **gốc** của màn đó (`Host`) thay vì từ chỗ hàng phụ
/// nằm (`accessoryRows` ⇒ `AnyView` ⇒ `VStack` ⇒ `ScrollView`).
///
/// Vì sao (1.3.1194): trên iOS 26, nội dung sheet trình bày từ sâu trong cây view của một sheet khác bị SwiftUI **dựng lại**
/// mỗi khi trạng thái trình bày đổi (focus, bàn phím…) ⇒ mọi `@State` của sheet con về ban đầu. Log máy anh Bửu 2026-12-02:
/// mỗi lần như vậy màn Thêm / Sửa tiền tố, hậu tố hiện `#tag` mới của bộ giữ focus kèm "mở sheet" ⇒ bấm AA thì nháy rồi chữ ô
/// nghĩa về như cũ, chạm ô nhập lần đầu thì bàn phím tự tắt. Apple (DTS, diễn đàn developer.apple.com thread 844462 / 813456):
/// lỗi của iOS 26, sửa ở iOS 27; cách tránh là trình bày từ gốc của sheet ngoài.
///
/// Hàng phụ đọc `@Environment(\.dictEntryChildSheetPresenter)`, có thì `present(...)`; `nil` (hàng dùng ngoài màn Sửa từ) thì
/// tự `.sheet` như trước. Một lúc chỉ một sheet con. Sheet con cần mở tiếp sheet của nó thì gắn `.glassPremeasuredSheet` ở
/// gốc sheet con đó — **phủ lên**, sheet con đứng yên phía dưới (1.3.1203, khuôn màn Quản lý tiền tố, hậu tố ⇒ Thêm / Sửa);
/// đừng đóng sheet con rồi mở lại (anh Bửu: "tắt sheet con thì mở lên khó chịu lắm").
struct DictEntryEditChildSheet: Identifiable {
    let id = UUID()
    /// Tên cho log `🧩 [DictEdit]`.
    let name: String
    let content: AnyView
    /// Chạy sau khi sheet đóng xong (lưu, vuốt hay `dismiss()`).
    let onDismiss: () -> Void

    init<Content: View>(name: String, onDismiss: @escaping () -> Void = {}, @ViewBuilder content: () -> Content) {
        self.name = name
        self.onDismiss = onDismiss
        self.content = AnyView(content())
    }

    /// Lối trình bày của màn Sửa từ đang chứa hàng phụ.
    struct Presenter {
        let present: (DictEntryEditChildSheet) -> Void
        /// Đóng sheet con đang mở (nếu có); `onDismiss` của nó chạy sau khi đóng xong.
        let dismiss: () -> Void
    }

    fileprivate struct PresenterKey: EnvironmentKey {
        static let defaultValue: Presenter? = nil
    }

    /// `onDismiss` của sheet đang mở — giữ ngoài `@State` có quan sát để khỏi vẽ lại màn Sửa từ đúng lúc trình bày.
    fileprivate final class PendingDismiss {
        var action: (() -> Void)?
    }

    /// Chỗ trình bày ở gốc màn Sửa từ. Môi trường gắn **trước** chỗ trình bày ⇒ không lan vào sheet con (màn con là một màn
    /// Sửa từ khác, tự có chỗ trình bày của nó). Từ 1.3.1200 sheet con là **sheet đo trước** (`.glassPremeasuredSheet` — màn
    /// Thêm / Sửa tiền tố, hậu tố và màn Quản lý trượt lên đúng chiều cao ngay lần đầu; `UIHostingController` riêng ⇒ cũng
    /// không dính lỗi dựng lại của iOS 26).
    struct Host: ViewModifier {
        @State private var current: DictEntryEditChildSheet? = nil
        @State private var pending = PendingDismiss()

        func body(content: Content) -> some View {
            content
                .environment(\.dictEntryChildSheetPresenter, Presenter(present: present, dismiss: dismiss))
                .glassPremeasuredSheet(item: $current, key: "Sheet con của Sửa từ", onDismiss: didDismiss) { sheet in
                    sheet.content
                }
        }

        private func present(_ sheet: DictEntryEditChildSheet) {
            if let current {
                AppLogger.shared.log("❌ [DictEdit] bỏ mở \(sheet.name): \(current.name) còn đang mở")
                return
            }
            AppLogger.shared.log("🧩 [DictEdit] mở sheet con \(sheet.name)")
            pending.action = sheet.onDismiss
            current = sheet
        }

        private func dismiss() {
            guard current != nil else { return }
            current = nil
        }

        private func didDismiss() {
            let action = pending.action
            pending.action = nil
            AppLogger.shared.log("🧩 [DictEdit] sheet con đã đóng")
            action?()
        }
    }
}

extension EnvironmentValues {
    /// `nil` ngoài màn Sửa từ.
    var dictEntryChildSheetPresenter: DictEntryEditChildSheet.Presenter? {
        get { self[DictEntryEditChildSheet.PresenterKey.self] }
        set { self[DictEntryEditChildSheet.PresenterKey.self] = newValue }
    }
}

extension View {
    /// Gắn ở gốc màn Sửa từ — xem `DictEntryEditChildSheet`.
    func dictEntryChildSheetHost() -> some View {
        modifier(DictEntryEditChildSheet.Host())
    }
}
