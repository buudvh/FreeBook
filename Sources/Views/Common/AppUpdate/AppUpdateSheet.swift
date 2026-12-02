import SwiftUI

/// Sheet "Bản cập nhật mới" (mở từ dải báo ở Kệ hoặc hàng ở Cài đặt › Thông Tin): danh sách thay đổi của bản mới,
/// hướng dẫn cập nhật trong LiveContainer, nút "Mở LiveContainer" và "Bỏ qua bản này".
///
/// Không có nút "Cập nhật ngay": app đang chạy bên trong LiveContainer gọi `livecontainer://install` thì LiveContainer
/// chỉ báo "mở lại LiveContainer để cài" (đọc từ mã LiveContainer). Nút "Mở LiveContainer" dùng
/// `livecontainer://livecontainer-launch?bundle-name=ui` — chuyển về màn chính LiveContainer (có hộp xác nhận); chưa
/// thử trên máy. Mở sheet ⇒ đánh dấu đã xem (tắt chấm đỏ tab Cài Đặt).
struct AppUpdateSheet: View {
    let update: AppUpdateInfo

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header

                if !update.notes.isEmpty {
                    panel {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(update.notes.enumerated()), id: \.offset) { _, note in
                                Text(verbatim: "• \(note)")
                                    .font(.subheadline)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                Text("Cách cập nhật")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                panel {
                    Text("Mở LiveContainer › Sources › Refresh › Install, chọn thay app cũ để giữ dữ liệu.")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button(action: openLiveContainer) {
                    Label("Mở LiveContainer", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.appFilled)
                .padding(.top, 8)

                Button {
                    AppUpdateRepository.shared.skipCurrent()
                    dismiss()
                } label: {
                    Text("Bỏ qua bản này")
                        .font(.body)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Color(UIColor.tertiarySystemFill), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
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

    /// Tiêu đề sheet tự dựng = tiêu đề trang (22pt đậm, không co chữ — dài thì cắt đuôi); icon cùng cỡ chữ tiêu đề.
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.square")
                    .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("Bản cập nhật mới")
                    .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Text("\(update.display) · đang dùng \(AppVersionInfo.display)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AppGlassSheetModifier.rowFill, in: RoundedRectangle(cornerRadius: 12))
    }

    /// Dừng phát nền trước (`LiveContainerSwitchPreparer`, 1.3.824): đang nghe mà chuyển thì LiveContainer tự tắt app nhưng
    /// iOS không mở lại.
    private func openLiveContainer() {
        guard let url = AppUpdateRepository.shared.openLiveContainerURL else { return }
        let openURL = openURL
        Task {
            await LiveContainerSwitchPreparer.prepare()
            openURL(url) { accepted in
                if !accepted {
                    ToastManager.shared.show(message: "Không mở được LiveContainer", type: .error, recordsInInbox: false)
                }
            }
        }
    }
}
