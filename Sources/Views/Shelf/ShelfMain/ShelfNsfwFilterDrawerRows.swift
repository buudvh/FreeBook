import SwiftUI

/// Nhóm **"NSFW"** của ngăn kéo `…`: vạch ngăn + tiêu đề + ba hàng chọn của bộ lọc NSFW của Kệ (`ShelfNsfwFilter`: Không
/// hiển thị NSFW / Tất cả / Chỉ NSFW). Dùng ở ngăn kéo tab Kệ Sách (1.3.778, thay công tắc NSFW chung cũ) và ngăn kéo trang
/// chi tiết playlist (1.3.1222). Đọc / ghi `ShelfNsfwFilterState` (singleton, không qua state của màn) nên ngăn kéo ở cửa sổ
/// riêng vẫn thấy dấu tích mới sau `refreshContent()` của `SideDrawerOptionRow`; chọn ở đâu thì Kệ, playlist và công tắc
/// NSFW chung cùng đổi theo.
struct ShelfNsfwFilterDrawerRows: View {
    @Environment(\.sideDrawerMenuDismiss) private var drawer

    var body: some View {
        let state = ShelfNsfwFilterState.shared
        SideDrawerDivider()
        SideDrawerSectionHeader("NSFW")
        ForEach(ShelfNsfwFilter.allCases, id: \.self) { mode in
            SideDrawerOptionRow(mode.title, isSelected: state.mode == mode) {
                if mode != .hide, !RepositoryFilterPolicy.includesNsfwPreference {
                    AppLockNsfwGate.requestEnable {
                        state.select(mode)
                        drawer.refreshContent()
                    }
                } else {
                    state.select(mode)
                }
            }
        }
    }
}
