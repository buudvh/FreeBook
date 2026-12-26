import SwiftUI

/// Cửa hỏi Face ID trước khi **bật** công tắc NSFW ("Khoá nội dung nhạy cảm"). Tắt thì không hỏi. Mọi nút bật công tắc
/// (`RepositoryFilterPolicy.includeNsfwDefaultsKey`) phải đi qua đây.
@MainActor
enum AppLockNsfwGate {
    static func requestEnable(_ enable: @escaping @MainActor () -> Void) {
        guard AppLockSettings.locksNsfw else { return enable() }
        Task {
            let outcome = await AppLockAuthenticator.shared.authenticate(reason: "Hiện nội dung nhạy cảm")
            if outcome != .denied { enable() }
        }
    }

    static func binding(_ source: Binding<Bool>) -> Binding<Bool> {
        Binding(
            get: { source.wrappedValue },
            set: { isOn in
                guard isOn, !source.wrappedValue else {
                    source.wrappedValue = isOn
                    return
                }
                MainActor.assumeIsolated { requestEnable { source.wrappedValue = true } }
            }
        )
    }
}
