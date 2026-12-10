import SwiftUI

/// Nhãn ở góc trên-phải icon của tiện ích NSFW (`RepositoryFilterPolicy.isNsfwSource`). Ghi **"18+"** (1.3.1281 — anh Bửu:
/// "Sửa chữ nfsw ở góc mỗi cover của ext nfsw thành 18+"; ngoại lệ của luật "chỉ ghi NSFW" ở `AGENTS.md`), chữ trắng nền đỏ.
///
/// Cỡ co theo icon (anh Bửu: "nhiều cover nhỏ tí nhưng nfsw lại y 1 size dẫn đến chữ to quá khổ" — trước có sàn 7pt nên nhãn
/// to hơn cả icon 12–14pt): chữ = 0,3 × cỡ icon, trần 13pt; icon dưới `textMinIconSize` chỉ có **chấm đỏ** viền trắng
/// (đường kính 0,4 × cỡ icon) — chữ ở cỡ đó chỉ còn 4–5pt (anh chọn chấm đỏ). Độ lệch ra ngoài góc tính theo cỡ nhãn.
struct ExtensionNsfwBadge: View {
    let iconSize: CGFloat

    /// Icon nhỏ hơn mức này (thẻ bìa Kệ 12pt, hàng danh sách / mục lục 14pt, Chi tiết 16pt, Tìm name 18pt) ⇒ chấm đỏ.
    static let textMinIconSize: CGFloat = 20

    var body: some View {
        Group {
            if iconSize < Self.textMinIconSize {
                dot
            } else {
                label
            }
        }
        .accessibilityLabel(Text("Nội dung nhạy cảm"))
    }

    private var dot: some View {
        let diameter = iconSize * 0.4
        return Circle()
            .fill(Color.red)
            .overlay(Circle().strokeBorder(Color.white, lineWidth: 0.75))
            .frame(width: diameter, height: diameter)
            .offset(x: diameter * 0.3, y: -diameter * 0.3)
    }

    private var label: some View {
        let fontSize = min(13, iconSize * 0.3)
        return Text("18+")
            .font(.system(size: fontSize, weight: .heavy))
            .foregroundColor(.white)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, fontSize * 0.3)
            .padding(.vertical, max(1, fontSize * 0.08))
            .background(Color.red, in: Capsule())
            .offset(x: fontSize * 0.9, y: -fontSize * 0.5)
    }
}
