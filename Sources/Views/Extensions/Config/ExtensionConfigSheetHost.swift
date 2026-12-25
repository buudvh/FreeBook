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

    /// Sheet UIKit không thừa hưởng environment ⇒ tự gắn `modelContainer`.
    @ViewBuilder
    fileprivate static func screen(_ ext: Extension) -> some View {
        if let container = DownloadManager.shared.container {
            ExtensionConfigView(ext: ext).modelContainer(container)
        } else {
            ExtensionConfigView(ext: ext)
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

    /// `Form` không có chiều cao tự nhiên ⇒ mở thẳng trang lớn, không đo.
    func extensionConfigSheet(item: Binding<Extension?>, onDismiss: @escaping () -> Void) -> some View {
        premeasuredSheet(
            item: item,
            key: { _ in "Cấu hình tiện ích" },
            startsLarge: true,
            onDismiss: onDismiss,
            background: { DrawerGlassSheetBackground() },
            content: { ExtensionConfigSheetHost.screen($0).modifier(GlassPremeasuredSheetChrome()) }
        )
    }
}
