import SwiftUI

/// Sheet "Bản cập nhật mới" (mở từ hàng "Có bản mới" ở Cài đặt › Thông Tin): thân trang là `AppUpdateDetailContent` —
/// dùng chung với trang con "Bản cập nhật mới" của sheet hub (`FloatingHubAppUpdatePage`, 1.3.1410; trước đó sheet này
/// còn mở từ dải báo ở Kệ). Mở sheet ⇒ đánh dấu đã xem (tắt chấm đỏ tab Cài Đặt).
struct AppUpdateSheet: View {
    let update: AppUpdateInfo

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            AppUpdateDetailContent(update: update, showsTitle: true, onSkip: { dismiss() })
                .padding(.horizontal, HeaderMetrics.horizontalMargin)
                .padding(.vertical, 20)
        }
        // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước là nửa
        // màn). Lần đầu 490 (tính theo phần tử): lề trên 20 · tiêu đề + dòng phụ 52 · 12 · panel ~5 thay đổi 134 · 12 ·
        // "Cách cập nhật" 20 · 12 · panel hướng dẫn 2 dòng 60 · 12 · "Mở LiveContainer" 8 + 44 · 12 · "Bỏ qua bản này" 38 ·
        // lề dưới 20 · vạch home 34. Từ lần sau mở đúng số đã nhớ, không đổi nấc khi đang mở.
        .fittedSheet("Bản cập nhật mới", fallbackHeight: 490)
        .presentationDragIndicator(.visible)
        .onAppear { AppUpdateRepository.shared.markSeen() }
    }
}
