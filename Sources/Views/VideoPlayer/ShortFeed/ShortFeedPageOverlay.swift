import SwiftUI

/// Lớp chữ + nút của một trang feed, nằm trên video:
/// - cột phải: lưu lên Kệ (`AppGlyph.bookPlus`; đã ở kệ ⇒ `bookCheck` xanh lá; đang lưu ⇒ vòng xoay), ⓘ mở màn xem phim;
/// - dưới trái: tên (đã dịch, viết hoa chữ đầu mỗi từ) một dòng + mô tả **luôn giữ 2 dòng** (không xô bố cục khi trang
///   không có mô tả);
/// - đáy: thanh tiến độ cao cố định — chỉ trang đang xem đọc `ShortFeedProgress` (nhịp 0,5 s chỉ vẽ lại thanh này).
///
/// Phần chữ không nhận chạm (chạm xuyên xuống trang: dừng / phát, chạm đúp lưu); chỉ các nút nhận chạm.
struct ShortFeedPageOverlay: View {
    let title: String
    let description: String
    let isSaved: Bool
    let isSaving: Bool
    let showsProgress: Bool
    let progress: ShortFeedProgress
    let bottomInset: CGFloat
    let onSave: () -> Void
    let onInfo: () -> Void

    private static let buttonSize: CGFloat = 44
    private static let progressHeight: CGFloat = 3

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 12) {
                infoBlock
                    .allowsHitTesting(false)
                actionColumn
            }
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.bottom, 12)
            ProgressBar(progress: progress, isVisible: showsProgress)
                .frame(height: Self.progressHeight)
                .padding(.bottom, bottomInset)
        }
        .background(alignment: .bottom) {
            LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                .frame(height: 240 + bottomInset)
                .allowsHitTesting(false)
        }
    }

    private var infoBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .lineLimit(1)
            Text(description)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(2, reservesSpace: true)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actionColumn: some View {
        VStack(spacing: 16) {
            Button(action: onSave) {
                ZStack {
                    if isSaving {
                        ProgressView()
                            .tint(.white)
                    } else if isSaved {
                        AppGlyph.bookCheck.image(size: 30)
                            .foregroundStyle(.green)
                    } else {
                        AppGlyph.bookPlus.image(size: 30)
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: Self.buttonSize, height: Self.buttonSize)
                .contentShape(Rectangle())
            }
            .disabled(isSaving)
            .accessibilityLabel(isSaved ? "Đã ở kệ" : "Thêm vào kệ")

            Button(action: onInfo) {
                Image(systemName: "info.circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: Self.buttonSize, height: Self.buttonSize)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Mở màn xem phim")
        }
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
    }

    /// Thanh tiến độ: luôn chiếm chỗ; trang không phải trang đang xem thì trong suốt và không đọc tiến độ.
    private struct ProgressBar: View {
        let progress: ShortFeedProgress
        let isVisible: Bool

        var body: some View {
            let fraction = isVisible ? progress.fraction : 0
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(isVisible ? 0.25 : 0))
                    Rectangle()
                        .fill(Color.white.opacity(0.9))
                        .frame(width: proxy.size.width * fraction)
                }
            }
            .allowsHitTesting(false)
        }
    }
}
