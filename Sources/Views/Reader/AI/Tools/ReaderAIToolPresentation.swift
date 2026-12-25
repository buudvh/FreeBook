import SwiftUI

/// Hai màn của công cụ tiện ích mở từ màn AI: trang "Công cụ AI" và trình duyệt cho nguồn web AI dẫn.
struct ReaderAIToolPresentation: ViewModifier {
    @Binding var showingTools: Bool
    @Binding var openedWebLink: AIExtensionToolOutput.Link?
    /// Provider và model đang chọn trong đoạn chat.
    let profileId: String
    let model: String

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showingTools) {
                Group {
                    NavigationStack { AIExtensionToolsView(isPresentedAsSheet: true, chatProfileId: profileId, chatModel: model) }
                        .presentationDragIndicator(.visible)
                }
                .appGlassSheet()
            }
            .fullScreenCover(item: $openedWebLink) { browser($0) }
            // Sau mọi `.sheet` ở trên và của màn AI ⇒ Công cụ AI và Cài đặt AI đều nhận được chỗ mở này.
            .extensionConfigSheetHost()
    }

    /// Màn AI mở từ hub trình bày bằng UIKit, không thừa hưởng `modelContainer`.
    @ViewBuilder
    private func browser(_ link: AIExtensionToolOutput.Link) -> some View {
        if let container = DownloadManager.shared.container {
            BypassWebView(urlString: link.url).modelContainer(container)
        } else {
            BypassWebView(urlString: link.url)
        }
    }
}
