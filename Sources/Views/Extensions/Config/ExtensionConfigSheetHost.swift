import SwiftUI

/// Mở màn **Cấu hình tiện ích** bằng sheet UIKit tách riêng (`.premeasuredSheet`, trang lớn) thay cho `.sheet` lồng.
///
/// Vì sao (1.3.1445): chuỗi Reader ⇒ màn AI ⇒ sheet Công cụ AI ⇒ `.sheet` Cấu hình bị SwiftUI dựng lại khi Reader vẽ lại (TTS sang
/// đoạn), `@State` của trang Công cụ AI về ban đầu ⇒ màn Cấu hình tự đóng. Chỗ này giữ trạng thái ở **gốc** màn ngoài
/// (`.extensionConfigSheetHost()`), trang con mở qua `@Environment(\.extensionConfigPresenter)`.
struct ExtensionConfigSheetHost: ViewModifier {
    /// `onClose` chạy sau khi màn Cấu hình đóng xong.
    struct Presenter {
        let present: (_ ext: Extension, _ onClose: @escaping () -> Void) -> Void
    }

    fileprivate struct PresenterKey: EnvironmentKey {
        static let defaultValue: Presenter? = nil
    }

    @State private var configuring: Extension?
    @State private var onClose: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .environment(\.extensionConfigPresenter, Presenter { ext, onClose in
                self.onClose = onClose
                configuring = ext
            })
            .extensionConfigSheet(item: $configuring) {
                onClose?()
                onClose = nil
            }
    }
}

extension EnvironmentValues {
    /// `nil` khi màn ngoài không gắn `.extensionConfigSheetHost()`.
    var extensionConfigPresenter: ExtensionConfigSheetHost.Presenter? {
        get { self[ExtensionConfigSheetHost.PresenterKey.self] }
        set { self[ExtensionConfigSheetHost.PresenterKey.self] = newValue }
    }
}

extension View {
    /// Gắn ở gốc màn ngoài, xem `ExtensionConfigSheetHost`.
    func extensionConfigSheetHost() -> some View {
        modifier(ExtensionConfigSheetHost())
    }

    /// Màn Cấu hình tiện ích, sheet trang lớn. `onImport`: xem `ExtensionConfigView.onImport`.
    func extensionConfigSheet(
        item: Binding<Extension?>,
        onDismiss: @escaping () -> Void,
        onImport: ((_ detailUrl: String, _ extensionPackageId: String, _ sourceName: String) -> Void)? = nil
    ) -> some View {
        glassLargePremeasuredSheet(item: item, key: "Cấu hình tiện ích", onDismiss: onDismiss) { ext in
            ExtensionConfigView(ext: ext, onImport: onImport)
        }
    }
}
