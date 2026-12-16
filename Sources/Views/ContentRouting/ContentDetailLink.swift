import SwiftUI

/// Thay cho `NavigationLink(destination: BookDetailView(...))` của một item danh sách: nguồn video / âm thanh ⇒ **nút** mở
/// màn xem phim / màn nghe (`ContentDetailRouter`), loại khác ⇒ `NavigationLink` tới `BookDetailView` y như cũ. Kiểu nút
/// (`.buttonStyle`) gắn ở ngoài áp cho cả hai nhánh.
struct ContentDetailLink<Label: View>: View {
    let item: ExtensionItemResult
    let packageId: String
    let sourceName: String
    /// `bookId` chỗ gọi vẫn truyền cho `BookDetailView` (giữ đúng dạng cũ của từng màn); phim / âm thanh không dùng.
    let detailBookId: String
    @ViewBuilder let label: () -> Label

    @Environment(\.modelContext) private var modelContext
    /// Màn danh sách đặt (`.shortFeedListContext`) ⇒ item `short` mở feed với cả hàng chờ của màn.
    @Environment(\.shortFeedListContext) private var shortFeedListContext

    var body: some View {
        if ContentDetailRouter.opensDirectly(item: item, packageId: packageId) {
            Button {
                open()
            } label: {
                label()
            }
        } else {
            NavigationLink(destination: BookDetailView(
                bookId: detailBookId,
                extensionPackageId: packageId,
                initialDetailUrl: item.link,
                sourceName: sourceName,
                initialHost: item.host
            )) {
                label()
            }
        }
    }

    private func open() {
        let container = modelContext.container
        if ContentDetailRouter.isShortFeedItem(itemType: item.type, packageId: packageId),
           let launch = shortFeedListContext?.makeLaunch(item) {
            ContentDetailRouter.openShortFeed(launch, modelContainer: container)
            return
        }
        ContentDetailRouter.openIfVideo(item, packageId: packageId, sourceName: sourceName, modelContainer: container)
    }
}
