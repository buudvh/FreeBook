import SwiftUI

/// Hai màn của công cụ tiện ích mở từ màn AI: trang "Công cụ AI" và trình duyệt cho nguồn web AI dẫn.
struct ReaderAIToolPresentation: ViewModifier {
    @Binding var showingTools: Bool
    @Binding var openedWebLink: AIExtensionToolOutput.Link?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showingTools) {
                Group {
                    NavigationStack { AIExtensionToolsView(isPresentedAsSheet: true) }
                        .presentationDragIndicator(.visible)
                }
                .appGlassSheet()
            }
            .fullScreenCover(item: $openedWebLink) { browser($0) }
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
