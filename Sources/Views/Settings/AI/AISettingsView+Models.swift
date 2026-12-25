import SwiftUI

/// Khối model của trang "Sửa profile" — cùng các hàng với sheet thêm provider (`AIModelSectionRows`).
extension AISettingsView {
    internal var modelManagementRows: some View {
        AIModelSectionRows(
            list: Binding(
                get: { config.activeProfile.modelList },
                set: { newList in
                    var profile = config.activeProfile
                    profile.modelList = newList
                    config.updateActiveProfile(profile)
                }
            ),
            providerName: config.activeProfile.name,
            isLoadDisabled: config.activeProfile.baseURL.isEmpty,
            load: { try await AIModelCatalogLoader.fetch(for: config.activeProfile) }
        )
    }
}
