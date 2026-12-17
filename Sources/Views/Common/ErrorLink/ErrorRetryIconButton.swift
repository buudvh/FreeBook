import SwiftUI

/// Nút "Thử lại" chỉ icon đứng cạnh `ErrorLinkButton(style: .icon)` (la bàn "Mở link lỗi") ở dải lỗi gọn — cùng khuôn với
/// la bàn: icon vòng tròn viền 17pt nửa đậm, khung 36×36 ⇒ hai nút thẳng hàng, cùng cỡ, cùng kiểu.
///
/// 1.3.1375 (anh Bửu: "nút mở brower và reload chỗ lỗi bị lệch"): trước đó ↻ là `arrow.clockwise.circle.fill` cỡ `.title3`
/// không khung, la bàn khung 36 ⇒ dải lỗi màn xem phim (canh `.top`) đặt ↻ cao hơn la bàn ~6 pt, một nút đặc một nút viền.
/// Dải lỗi mới có cặp la bàn + thử lại thì dùng nút này, đừng tự vẽ ↻.
struct ErrorRetryIconButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.clockwise.circle")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.white)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Thử lại")
    }
}
