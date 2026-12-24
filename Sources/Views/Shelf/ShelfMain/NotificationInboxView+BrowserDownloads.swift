import SwiftUI

/// Phần **file tải từ trình duyệt** của khối "Đang chạy" trong `NotificationInboxView` (1.3.1421): lượt đang tải có thanh
/// tiến độ + nút Huỷ, lượt lỗi (kể cả lượt bị cắt vì app tắt) ở lại chờ "Bỏ qua" như dòng tải model. Tải xong thì dòng
/// biến mất: kết quả đã có toast, file cần quyết định nằm ở mục "Cần xem" của sheet hub.
///
/// Struct riêng, observe riêng để chỉ khối này vẽ lại theo nhịp tiến độ (khuôn `StoryActivityRows`).
extension NotificationInboxView {
    struct BrowserDownloadRows: View {
        @ObservedObject private var session = BrowserDownloadSession.shared
        @ObservedObject private var imports = BookImportProgressCenter.shared

        var body: some View {
            ForEach(session.activityItems) { item in
                runningRow(item)
            }
            ForEach(session.failures) { failure in
                failureRow(failure)
            }
        }

        private func runningRow(_ item: BrowserDownloadSession.Item) -> some View {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "arrow.down.circle")
                    .foregroundStyle(Color.teal)
                    .font(.title3)
                    .symbolEffect(.pulse, options: .repeating)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 6) {
                    title(item.fileName)
                    Text(item.activityDetail)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                        .lineLimit(2)
                    ProgressView(value: item.activityFraction)
                    if item.phase == .downloading {
                        Button(role: .destructive) {
                            session.cancel(id: item.id)
                        } label: {
                            Text("Huỷ")
                        }
                        .buttonStyle(.bordered)
                        .font(.footnote)
                        .accessibilityLabel(Text("Huỷ tải \(item.fileName)"))
                    }
                }
            }
            .padding(.vertical, 2)
        }

        private func failureRow(_ failure: BrowserDownloadSession.Failure) -> some View {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color.orange)
                    .font(.title3)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 6) {
                    title(failure.fileName)
                    Text("Tải lỗi: \(failure.reason)")
                        .font(.footnote)
                        .foregroundStyle(Color.red)
                        .lineLimit(2)
                    ActivityDismissButton { session.dismissFailure(id: failure.id) }
                }
            }
            .padding(.vertical, 2)
        }

        private func title(_ text: String) -> some View {
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}
