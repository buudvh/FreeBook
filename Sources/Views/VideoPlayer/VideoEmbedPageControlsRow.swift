import SwiftUI

/// Công tắc **"Dùng nút của trang"** của ngăn kéo `⋯`, chỉ hiện với phim nhúng mà app điều khiển được: bật ⇒ hiện nút của
/// trình phát trong trang và cho chạm thẳng vào trang (đổi giọng lồng tiếng, chọn mục trang mới có); tắt ⇒ về nút của app.
struct VideoEmbedPageControlsRow: View {
    let session: VideoPlaybackSession

    var body: some View {
        if session.canControlEmbed {
            SideDrawerToggleRow(
                "Dùng nút của trang",
                systemImage: "hand.tap",
                isOn: Binding(
                    get: { session.embedControl.usesPageControls },
                    set: { session.setUsesPageControls($0) }
                )
            )
        }
    }
}
