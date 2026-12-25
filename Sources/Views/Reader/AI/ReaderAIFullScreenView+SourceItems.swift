import SwiftData
import SwiftUI

/// Kết quả AI tìm bằng tiện ích (`AISourceItem`): bấm link trong câu trả lời để mở.
extension ReaderAIFullScreenView {
    /// Mọi kết quả đã tìm trong phiên này, cũ trước mới sau, để câu hỏi tiếp ("đọc thử truyện thứ hai") vẫn dùng lại được.
    internal var foundSourceItems: [AISourceItem] {
        currentSession.messages.flatMap { $0.toolSteps ?? [] }.flatMap { $0.items ?? [] }
    }

    @MainActor
    internal func openSourceItem(_ id: String) {
        guard let item = foundSourceItems.last(where: { $0.id == id }), item.group != ExtensionFilterGroups.nameGroup else {
            ToastManager.shared.show(message: "Không mở được kết quả này, nhờ AI tìm lại", type: .error)
            return
        }
        guard let container = DownloadManager.shared.container,
              ExtensionLibraryRepository.snapshot(packageId: item.packageId) != nil else {
            ToastManager.shared.show(message: "Tiện ích \(item.sourceName) không còn trong máy", type: .error)
            return
        }
        AppLogger.shared.log("🤖 [AI] Mở kết quả tìm ở \(item.sourceName)")
        let opened = ContentDetailRouter.openIfVideo(
            packageId: item.packageId,
            detailUrl: item.link,
            sourceName: item.sourceName,
            host: item.host,
            title: item.name,
            coverUrl: item.cover,
            itemType: item.itemType,
            author: item.author,
            modelContainer: container
        )
        guard !opened else { return }
        openedSourceItem = item
    }

    /// Trang Chi tiết dùng nút quay lại của hệ thống, đóng là về đúng chỗ đang xem kết quả.
    @ViewBuilder
    internal func sourceItemDetail(_ item: AISourceItem) -> some View {
        // Màn AI mở từ hub trình bày bằng UIKit, không thừa hưởng `modelContainer`.
        if let container = DownloadManager.shared.container {
            BookDetailView(
                bookId: item.link,
                extensionPackageId: item.packageId,
                initialDetailUrl: item.link,
                sourceName: item.sourceName,
                initialHost: item.host
            )
            .modelContainer(container)
        }
    }
}
