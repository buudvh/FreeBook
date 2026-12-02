import SwiftUI

/// Một chip rule trong thẻ Rule của panel Dịch.
///
/// Gọn một dòng từ 1.3.1205 (anh Bửu: "hiển thị dòng thứ mấy của mỗi chip rule trên dịch gọn hơn", chọn kiểu "#12 nhỏ"
/// ở mockup https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb): "#dòng" nhỏ mờ + mẫu rule (+ ✓ khi thắng). Phạm vi và
/// trạng thái ("dòng 12 · chung · thua dòng 3") đọc ở dòng nghĩa rule bên dưới cho chip đang chọn — trước đó chip hai
/// dòng: badge phạm vi + mẫu / nhãn trạng thái.
///
/// Tương tác: **bấm** = chọn rule đó (thanh gốc tô lại cụm, dòng nghĩa đổi theo); **ấn giữ** = mở popup Bật / Tắt / Xoá.
/// Ấn giữ dùng `simultaneousGesture` như `dictSegmentButton` của panel Dịch để không tranh chấp với `Button` bên dưới.
struct ReaderRuleTraceChip: View {
    let trace: QuickTranslationRuleTrace
    let isSelected: Bool
    let onTap: () -> Void
    let onLongPress: () -> Void

    private var style: ReaderRuleChipStyle {
        ReaderRuleChipStyle(status: trace.status)
    }

    private var effectiveTextColor: Color {
        isSelected ? .white : style.textColor
    }

    private var effectiveFontWeight: Font.Weight {
        isSelected ? .bold : style.textWeight
    }

    private var effectiveBorderColor: Color {
        isSelected ? Color.accentColor : style.borderColor
    }

    private var effectiveBorderWidth: CGFloat {
        isSelected ? 1.6 : style.borderWidth
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 4) {
                Text("#\(trace.sourceLine)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .opacity(0.55)

                Text(trace.pattern)
                    .font(.system(size: 12.5, weight: effectiveFontWeight, design: .monospaced))
                    .lineLimit(1)

                if let mark = style.trailingMark {
                    Text(mark)
                        .font(.system(size: 11, weight: .heavy))
                }
            }
            .foregroundColor(effectiveTextColor)
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(Color(red: 0.12, green: 0.12, blue: 0.15))
            .cornerRadius(13)
            .overlay(
                RoundedRectangle(cornerRadius: 13)
                    .stroke(effectiveBorderColor, lineWidth: effectiveBorderWidth)
            )
            .padding(1)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onLongPress()
            }
        )
        .accessibilityLabel(
            "Rule dòng \(trace.sourceLine), \(trace.pattern), phạm vi \(trace.scope.label), \(ReaderRuleChipStyle.label(for: trace.status))"
        )
        .accessibilityHint("Nhấn để xem cụm áp dụng, nhấn giữ để sửa, bật, tắt hoặc xoá")
    }
}
