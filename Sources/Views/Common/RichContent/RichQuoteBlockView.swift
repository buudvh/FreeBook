import SwiftUI

/// Khối trích dẫn của bài diễn đàn / tin tức: vạch trái 3pt + nền thẻ. Trích dẫn dài (`foldable` — `data-fold` hoặc chữ >
/// `RichContentParser.foldLength`, ngưỡng không đổi) mặc định **gập**, kiểu A anh Bửu duyệt (kế hoạch 2026-12-15: "nút
/// xem thêm trong diễn đàn cho nội dung nhìn khá khó chịu" — trước đó khung gập `fontSize × 6` cắt nửa dòng thứ 5, nút
/// "Xem thêm ⌄" có nền đè lên chữ, mở ra thì nút `offset` + đệm 22pt nhảy xuống):
///
/// - Gập: cao đúng **3 dòng trọn** theo phông / cỡ / giãn dòng đang dùng (`foldHeight` — cắt giữa khoảng giãn sau dòng
///   thứ 3 khi khối mở đầu bằng một đoạn chữ); ~1,25 dòng cuối **mờ dần** về nền thẻ (mask, nền thẻ là màu mờ nên không phủ
///   màu lên chữ).
/// - Dưới nội dung là **hàng riêng**, không đè chữ: kẻ mảnh phía trên, "Xem thêm ⌄" / "Thu gọn ⌃" căn giữa, cỡ 0,8× chữ,
///   màu link; cả hàng là vùng chạm (cao 36). Mở ra hàng vẫn ở cuối khối — không offset, không đệm nhảy.
/// - Thu gọn ⇒ `richQuoteReveal` trước (màn đọc cuộn đầu hàng về tầm nhìn nếu nó đã trôi lên khỏi màn), rồi mới gập.
/// - Nội dung đo được không quá 3 dòng rưỡi (trích dẫn `data-fold` ngắn) ⇒ không gập, không có hàng "Xem thêm".
/// - **Trước khi đo** (khung đầu của hàng): chữ quá `foldLength` (`assumesLong`) chắc chắn dài ⇒ vẽ sẵn gập + mờ + hàng,
///   đo xong không đổi; trích dẫn `data-fold` ngắn hơn ⇒ chỉ cắt ở cao gập, chưa mờ, chưa vẽ hàng — đo ra dài thì thêm hàng
///   (cao thêm một hàng), ngắn thì giữ nguyên; không co lại sau `onAppear`.
struct RichQuoteBlockView<Content: View>: View {
    let style: RichContentStyle
    let foldable: Bool
    /// Chữ của trích dẫn quá `RichContentParser.foldLength` ⇒ chắc chắn dài hơn 3 dòng, vẽ đủ kiểu gập từ khung đầu.
    var assumesLong = true
    @ViewBuilder let content: () -> Content

    @State private var isExpanded = false
    /// Cao tự nhiên của nội dung (đo trước khi cắt); `nil` = chưa đo.
    @State private var naturalHeight: CGFloat?
    @Environment(\.richQuoteReveal) private var reveal
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let metrics = Metrics(style: style)
        let measuredLong = naturalHeight.map { $0 > metrics.foldHeight + metrics.lineStep * 0.5 }
        let showsToggle = foldable && (measuredLong ?? assumesLong)
        // Chưa đo vẫn cắt sẵn ở cao gập (khối ngắn thì không cắt gì) — mờ chỉ khi chắc dài, kẻo khối ngắn mờ một nhịp.
        let folded = foldable && (measuredLong ?? true) && !isExpanded
        let fades = folded && showsToggle
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                Rectangle()
                    .fill(style.secondaryColor.opacity(0.5))
                    .frame(width: 3)
                content()
                    // Nội dung luôn dựng đủ cao như trong `ScrollView` (ảnh theo tỉ lệ không bị ép vào khung gập).
                    .fixedSize(horizontal: false, vertical: true)
                    .background {
                        if foldable { measurer }
                    }
                    .frame(maxHeight: folded ? metrics.foldHeight : nil, alignment: .top)
                    .clipped()
                    .mask(alignment: .top) { fadeMask(folded: fades, height: metrics.fadeHeight) }
            }
            if showsToggle {
                toggleRow
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, showsToggle ? 0 : 8)
        .background(style.cardColor.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Gập

    /// Số đo theo phông / cỡ / giãn dòng của chữ thân bài (đoạn trong trích dẫn vẽ bằng đúng phông này).
    private struct Metrics {
        let lineStep: CGFloat
        let foldHeight: CGFloat
        let fadeHeight: CGFloat

        init(style: RichContentStyle) {
            let line = style.uiFont().lineHeight
            lineStep = line + style.lineSpacing
            // 3 dòng + 2 khoảng giãn giữa chúng + nửa khoảng giãn sau dòng 3: đường cắt rơi vào khe giữa dòng 3 và 4.
            foldHeight = 3 * line + 2.5 * style.lineSpacing
            fadeHeight = min(lineStep * 1.25, foldHeight)
        }
    }

    private var measurer: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { naturalHeight = proxy.size.height }
                .onChange(of: proxy.size.height) { _, height in naturalHeight = height }
        }
    }

    /// Mask luôn có mặt (mở ra là khối đặc) ⇒ đổi gập / mở không dựng lại nội dung.
    @ViewBuilder
    private func fadeMask(folded: Bool, height: CGFloat) -> some View {
        if folded {
            VStack(spacing: 0) {
                Color.black
                LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: height)
            }
        } else {
            Color.black
        }
    }

    // MARK: - Hàng Xem thêm / Thu gọn

    private var toggleRow: some View {
        Button(action: toggle) {
            HStack(spacing: 4) {
                Text(isExpanded ? "Thu gọn" : "Xem thêm")
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: style.fontSize * 0.65, weight: .semibold))
            }
            .font(style.font(scale: 0.8, weight: .semibold))
            .foregroundColor(style.linkColor)
            .frame(maxWidth: .infinity, minHeight: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(style.secondaryColor.opacity(0.3))
                .frame(height: 1 / max(displayScale, 1))
        }
        .padding(.top, 6)
        .accessibilityLabel(isExpanded ? "Thu gọn trích dẫn" : "Xem thêm trích dẫn")
    }

    private func toggle() {
        if isExpanded {
            reveal()
        }
        withAnimation(.easeInOut(duration: 0.2)) { isExpanded.toggle() }
    }
}
