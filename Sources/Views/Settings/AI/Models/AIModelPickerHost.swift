import SwiftUI

/// Mở bảng tick chọn model (`AIModelPickerSheet`) từ **gốc trang** thay cho `.sheet` gắn ở nút "Load từ API": nút đó nằm trong
/// hàng `Form` (hàng bị dựng lại khi danh sách model đổi, màn dưới vẽ lại…) ⇒ bảng tự đóng. Mỗi trang có nút gắn
/// `.aiModelPickerHost()` ở gốc của nó; nút mở qua `@Environment(\.aiModelPickerPresenter)`.
struct AIModelPickerHost: ViewModifier {
    struct Request: Identifiable {
        let id = UUID()
        let fetched: [String]
        let existing: [String]
        let onAdd: ([String]) -> Void
    }

    struct Presenter {
        let present: (Request) -> Void
    }

    fileprivate struct PresenterKey: EnvironmentKey {
        static let defaultValue: Presenter? = nil
    }

    @State private var request: Request?

    func body(content: Content) -> some View {
        content
            .environment(\.aiModelPickerPresenter, Presenter { request = $0 })
            .glassLargePremeasuredSheet(item: $request, key: "Chọn model muốn thêm") { request in
                AIModelPickerSheet(fetched: request.fetched, existing: request.existing, onAdd: request.onAdd)
            }
    }
}

extension EnvironmentValues {
    /// `nil` khi trang không gắn `.aiModelPickerHost()`.
    var aiModelPickerPresenter: AIModelPickerHost.Presenter? {
        get { self[AIModelPickerHost.PresenterKey.self] }
        set { self[AIModelPickerHost.PresenterKey.self] = newValue }
    }
}

extension View {
    /// Gắn ở gốc trang có `AIModelLoadButton`, xem `AIModelPickerHost`.
    func aiModelPickerHost() -> some View {
        modifier(AIModelPickerHost())
    }
}
