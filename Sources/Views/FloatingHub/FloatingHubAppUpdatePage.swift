import SwiftUI

/// Trang con "Bản cập nhật mới" của sheet hub (`FloatingHubSheet.Page.appUpdate`, 1.3.1410 — anh Bửu duyệt mockup: chạm ô
/// "Có bản mới" ở mục "Cần xem" mở trang này ngay trong sheet, có nút ‹ quay lại). Nội dung giống sheet "Bản cập nhật
/// mới" của Cài đặt (`AppUpdateDetailContent`). Trang **nhỏ** (đo chiều cao như trang chính); danh sách thay đổi dài quá
/// màn thì sheet đo trước tự cuộn (`scrollsWhenTall`).
///
/// Hiện ⇒ đánh dấu đã xem (`markSeen`: tắt chấm đỏ tab Cài Đặt, nút hub thôi nháy vì bản này). "Bỏ qua bản này" ⇒ về trang
/// chính (ô "Có bản mới" biến mất theo `AppUpdateRepository.showsNotice`).
struct FloatingHubAppUpdatePage: View {
    let update: AppUpdateInfo
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            AppUpdateDetailContent(update: update, showsTitle: false, onSkip: onBack)
        }
        .onAppear { AppUpdateRepository.shared.markSeen() }
    }

    /// Như trang "Tác vụ AI" (`FloatingHubAITaskListView.header`): `HeaderBackButton` + tiêu đề 22pt đậm ngay cạnh.
    private var header: some View {
        HStack(spacing: 0) {
            HeaderBackButton(action: onBack)

            Text("Bản cập nhật mới")
                .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.leading, -HeaderBackButton.titleOverlap)
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)
        }
    }
}
