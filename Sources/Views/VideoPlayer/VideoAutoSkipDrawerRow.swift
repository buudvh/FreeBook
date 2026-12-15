import SwiftUI

/// Công tắc **"Tự bỏ qua mở đầu / kết thúc"** của ngăn kéo `⋯` trình phát (đứng sau "Tự sang phim đề xuất"): nhớ **theo
/// tiện ích** (`VideoAutoSkipPreferenceStore`), mặc định tắt. Phiên chỉ đọc công tắc lúc đầu phát vừa vào một đoạn
/// `timeSkip` (`VideoPlaybackSession+AutoSkip`) nên đổi là có tác dụng ngay. Ẩn khi đang nhúng trang (không biết giây đang
/// phát) hoặc phiên rảnh.
///
/// Nhận `packageId` thay vì phiên để `init` không đọc trạng thái `@MainActor` của phiên.
struct VideoAutoSkipDrawerRow: View {
    let packageId: String?
    let isAvailable: Bool

    @State private var isOn: Bool

    init(packageId: String?, isAvailable: Bool) {
        self.packageId = packageId
        self.isAvailable = isAvailable
        _isOn = State(initialValue: VideoAutoSkipPreferenceStore.isEnabled(packageId: packageId))
    }

    var body: some View {
        if isAvailable {
            SideDrawerToggleRow(
                "Tự bỏ qua mở đầu / kết thúc",
                systemImage: "forward.end.alt",
                isOn: Binding(
                    get: { isOn },
                    set: { value in
                        guard value != isOn else { return }
                        isOn = value
                        VideoAutoSkipPreferenceStore.setEnabled(value, packageId: packageId)
                        AppLogger.shared.log("⏭️ [VideoPlayer] \(value ? "Bật" : "Tắt") tự bỏ qua mở đầu / kết thúc cho tiện ích \(packageId ?? "local")")
                    }
                )
            )
            // Ngăn kéo đang mở mà phim tự sang phim đề xuất của tiện ích khác ⇒ đọc lại công tắc của tiện ích mới.
            .onChange(of: packageId) { _, newValue in
                isOn = VideoAutoSkipPreferenceStore.isEnabled(packageId: newValue)
            }
        }
    }
}
