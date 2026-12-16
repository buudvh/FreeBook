import SwiftUI

/// Vỏ của màn xem phim (`VideoPlayerScreen(watch:)`) ở cả hai lối trình bày — `VideoWatchPresenter` (item danh sách) và
/// `VideoWatchRouteView` (router, trong `fullScreenCover`): `detail` báo phim ngắn nhiều tập (`format: "short"`) ⇒ model đặt
/// `shortDramaHandoff` (`VideoWatchModel+ShortDrama`) ⇒ vỏ thay màn xem bằng màn giữ chỗ `ShortDramaRouteView`, feed dọc
/// mở đè lên đó. Đóng feed ⇒ đóng luôn màn này (cùng `onDismiss` của màn xem; `nil` ⇒ `dismiss` của cover).
///
/// Feed đang mở (màn xem này là của nút ⓘ trên feed) ⇒ không chuyển, màn xem ở lại và tự phát như thường.
struct VideoWatchHandoffHost: View {
    let model: VideoWatchModel
    /// Như `VideoPlayerScreen(watch:onDismiss:)`: tham số = có hiệu ứng khi đóng; `nil` ⇒ `@Environment(\.dismiss)`.
    var onDismiss: ((Bool) -> Void)? = nil
    /// Vừa chuyển sang feed — presenter thôi coi màn này là "màn xem đang mở".
    var onHandoff: (() -> Void)? = nil

    @State private var dramaLaunch: BookContentLaunch?

    var body: some View {
        Group {
            if let dramaLaunch {
                ShortDramaRouteView(launch: dramaLaunch, onClose: closeAction, fallsBackToWatch: false)
            } else {
                VideoPlayerScreen(watch: model, onDismiss: onDismiss)
            }
        }
        .onAppear(perform: takeHandoff)
        .onChange(of: model.shortDramaHandoff != nil) { _, isPending in
            if isPending { takeHandoff() }
        }
    }

    private var closeAction: (() -> Void)? {
        guard let onDismiss else { return nil }
        return { onDismiss(true) }
    }

    private func takeHandoff() {
        guard dramaLaunch == nil, model.shortDramaHandoff != nil else { return }
        if ShortFeedPresenter.hasOpenFeed {
            model.declineShortDramaHandoff()
            return
        }
        guard let launch = model.acceptShortDramaHandoff() else { return }
        onHandoff?()
        dramaLaunch = launch
    }
}
