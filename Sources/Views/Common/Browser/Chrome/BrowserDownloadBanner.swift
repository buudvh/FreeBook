import SwiftUI

/// Dải tiến độ tải file của trình duyệt người dùng, đọc `BrowserDownloadSession.items` — nổi ở cuối vùng trang, ngay trên
/// dải báo popup bị chặn (cùng phong cách tối `systemGray6` của `BypassBrowserPopupBanner`).
///
/// - Đang tải: "Đang tải <tên> · 45%" (máy chủ không báo dung lượng ⇒ số MB đã nhận) + vạch tiến độ + ✕ huỷ.
/// - Tải xong, đang nhập / chờ xếp chỗ: "Đang nhập <tên>…" + vòng xoay, không huỷ được.
/// - Nhiều lượt cùng lúc ⇒ mỗi lượt một dải, xếp chồng.
struct BrowserDownloadBanner: View {
    @ObservedObject var downloads: BrowserDownloadSession

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        // Mới nhận vài byte: "0 KB" thay vì chữ "Zero KB".
        formatter.allowsNonnumericFormatting = false
        return formatter
    }()

    var body: some View {
        VStack(spacing: 0) {
            ForEach(downloads.items) { item in
                row(for: item)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: downloads.items.map(\.id))
    }

    private func row(for item: BrowserDownloadSession.Item) -> some View {
        HStack(spacing: 10) {
            if item.phase == .processing {
                ProgressView()
                    .controlSize(.small)
                    .tint(.white)
                    .frame(width: 22)
            } else {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.blue)
                    .frame(width: 22)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(item.phase == .processing ? "Đang nhập \(item.fileName)…" : "Đang tải \(item.fileName)")
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if item.phase == .downloading {
                        Text("· \(progressLabel(for: item))")
                            .monospacedDigit()
                            .fixedSize()
                    }
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)

                if item.phase == .downloading, let fraction = item.fraction {
                    ProgressView(value: fraction)
                        .tint(.blue)
                }
            }

            Spacer(minLength: 4)

            if item.phase == .downloading {
                Button {
                    downloads.cancel(id: item.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white.opacity(0.8))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Huỷ tải")
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .frame(minHeight: 48)
        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.35), radius: 8, y: 2)
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .environment(\.colorScheme, .dark)
    }

    private func progressLabel(for item: BrowserDownloadSession.Item) -> String {
        if let fraction = item.fraction {
            return "\(Int(fraction * 100))%"
        }
        return Self.byteFormatter.string(fromByteCount: item.receivedBytes)
    }
}
