import SwiftUI

/// Màn Cài đặt TTS mở từ nút "Giọng đọc" của sheet nghe (`TTSQuickControlSheet`). Bọc `TTSSettingsView` trong
/// `NavigationStack` để `NavigationLink` bên trong hoạt động đúng như khi điều hướng từ tab Cài đặt.
///
/// Từ 2026-12-05 trình bày **toàn màn** (`fullScreenCover`, anh Bửu: "cho giọng đọc hiển thị full màn, kiểu giống AI
/// ấy") thay cho sheet `.large` — sheet đó chồng lên sheet nghe nên iOS đẩy sheet nghe lùi ra sau (thu nhỏ), đóng thì
/// giật. Cover không vuốt đóng được ⇒ ⌄ trước tiêu đề (`TTSSettingsView.onClose`), nền trang thường (không kính). Tên
/// type giữ `…Sheet` cho khỏi đổi tên file.
struct TTSSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TTSSettingsView(isPresentedAsSheet: true, onClose: { dismiss() })
        }
        // Màn toàn màn có sheet con (chọn giọng, thay thế TTS…) ⇒ tự vẽ nền đặc phủ cả vùng an toàn (ui-conventions,
        // "Màn toàn màn thay sheet"; 1.3.1204 header màn Lọc name local từng thành trong suốt sau khi đóng sheet con).
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        // Mở được từ đĩa nghe (cửa sổ riêng, không thừa hưởng `.tint` của `MainTabView`) ⇒ tự gắn màu nhấn.
        .appAccentTint()
        // Vỏ chỉ biến mất khi **màn đóng thật** — vào trang con trong `NavigationStack` thì vỏ vẫn còn. Đây là chỗ báo kết
        // thúc phiên Cài đặt cho lối mở này (1.3.907) — nay chỉ còn nút "Giọng đọc" của sheet nghe (`TTSQuickControlSheet`,
        // `fullScreenCover` không có `onDismiss`; nút ⚙ của sheet Hẹn giờ cũ + host `TTSSettingsSheetHost` gỡ 2026-12-05).
        // Trước đây chỉ dựa `isPresented` ở màn gốc, mà cờ đó vẫn `true` lúc đóng ⇒ phiên kẹt ở "đang mở" ⇒ lần mở sau
        // không dừng đọc.
        .onDisappear { TTSSettingsPauseSession.finish(caller: "TTSSettingsSheet.onDisappear") }
    }
}
