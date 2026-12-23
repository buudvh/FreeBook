import SwiftUI

/// Thân trang "Bản cập nhật mới" (1.3.1410 — tách từ `AppUpdateSheet` để dùng chung): dòng phiên bản, danh sách thay đổi
/// của bản mới, hướng dẫn cập nhật trong LiveContainer, nút "Mở LiveContainer" và "Bỏ qua bản này". Không cuộn, không
/// lề — chỗ dùng tự lo:
/// - `AppUpdateSheet` (hàng "Có bản mới" ở Cài đặt › Thông Tin): bọc `ScrollView`, có tiêu đề + icon (`showsTitle`).
/// - `FloatingHubAppUpdatePage` (ô "Có bản mới" ở mục "Cần xem" của sheet hub): tiêu đề nằm ở hàng nút ‹ của trang con
///   nên `showsTitle == false`; trang nhỏ của sheet hub dài quá màn thì nơi trình bày tự cuộn.
///
/// Không có nút "Cập nhật ngay": app đang chạy bên trong LiveContainer gọi `livecontainer://install` thì LiveContainer
/// chỉ báo "mở lại LiveContainer để cài" (đọc từ mã LiveContainer). Nút "Mở LiveContainer" dùng
/// `livecontainer://livecontainer-launch?bundle-name=ui` — chuyển về màn chính LiveContainer (có hộp xác nhận); chưa
/// thử trên máy.
struct AppUpdateDetailContent: View {
    let update: AppUpdateInfo
    /// Dòng icon + "Bản cập nhật mới" 22pt đậm trên dòng phiên bản.
    let showsTitle: Bool
    /// Chạy sau `AppUpdateRepository.skipCurrent()` — chỗ dùng đóng sheet / về trang chính của hub.
    let onSkip: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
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
                onSkip()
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
    }

    /// Tiêu đề tự dựng = tiêu đề trang (22pt đậm, không co chữ — dài thì cắt đuôi); icon cùng cỡ chữ tiêu đề.
    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            if showsTitle {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.square")
                        .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                    Text("Bản cập nhật mới")
                        .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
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
