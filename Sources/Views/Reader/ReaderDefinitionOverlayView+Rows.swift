import SwiftUI

/// Hàng cuối của panel Dịch: hai bộ chọn (Loại NE / VP / PN, Phạm vi R / C) + nút **Lưu** cùng một hàng (1.3.1205, mockup
/// https://claude.ai/artifact/UfYyo4ohGyp4dYYSQxNewb — trước đó aa…AA chung hàng với hai bộ chọn, nút "Cập nhật" rộng hết
/// một hàng riêng và dải công cụ tra cứu ở cuối; aa…AA nay ở thẻ ô nghĩa, tra cứu thành menu "Tra" ở header).
///
/// Tách khỏi `ReaderDefinitionOverlayView.swift` ở 1.3.334 (baseline dòng của file đó); thành viên phải là `internal` vì
/// `private` trong Swift là phạm vi **file**.
extension ReaderDefinitionOverlayView {

    /// Bề ngang **cố định** của nút NE / VP / PN / R / C (mockup Pronoun khung 1 anh Bửu chọn: "nút loại còn khoảng
    /// 30 pt") — hai cụm cứng đặt trước, nút Lưu ôm chữ, khoảng trống còn lại ở giữa.
    private static let segmentButtonWidth: CGFloat = 30

    internal var footerView: some View {
        HStack(spacing: 6) {
            // Loại (NE / VP / PN). PN (Pronouns) không ghim được — ghim mặc định chỉ NE hoặc VP.
            HStack(spacing: 0) {
                dictSegmentButton(title: "NE", isSelected: saveTarget == .name, isPinned: pinnedSaveAsNameType == true) {
                    saveTarget = .name
                } onPin: {
                    onPinNameType(true)
                }

                dictSegmentButton(title: "VP", isSelected: saveTarget == .vietPhrase, isPinned: pinnedSaveAsNameType == false) {
                    saveTarget = .vietPhrase
                } onPin: {
                    onPinNameType(false)
                }

                dictSegmentButton(title: "PN", isSelected: saveTarget == .pronoun, isPinned: false) {
                    saveTarget = .pronoun
                }
                .accessibilityLabel("Pronoun")
            }
            .padding(2)
            // Nền bo góc thay cho `.cornerRadius` (cắt cả nhóm): ghim của nút nhô ra ngoài nhóm, không được bị cắt.
            .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))

            // Phạm vi (R vs C). PN chỉ có bản chung ⇒ cả cụm mờ, không bấm / không ghim được; `saveToBookSpecific`
            // giữ nguyên để chọn lại NE / VP thì R / C về như cũ.
            HStack(spacing: 0) {
                dictSegmentButton(title: "R", isSelected: saveToBookSpecific == true, isPinned: pinnedSaveToBookSpecific == true) {
                    saveToBookSpecific = true
                } onPin: {
                    onPinScope(true)
                }

                dictSegmentButton(title: "C", isSelected: saveToBookSpecific == false, isPinned: pinnedSaveToBookSpecific == false) {
                    saveToBookSpecific = false
                } onPin: {
                    onPinScope(false)
                }
            }
            .padding(2)
            .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
            .opacity(saveTarget.hasBookScope ? 1 : 0.35)
            .disabled(!saveTarget.hasBookScope)
            .allowsHitTesting(saveTarget.hasBookScope) // chặn cả cử chỉ nhấn giữ ghim, không chỉ nút

            Spacer(minLength: 4)

            Button(action: onSaveDefinition) {
                Label("Lưu", systemImage: "checkmark")
            }
            .buttonStyle(AppFilledButtonStyle(fullWidth: false, cornerRadius: 8, isCompact: true))
            .disabled(isSaving || customMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .frame(height: 36)
    }

    /// `onPin == nil` ⇒ nút không ghim được (PN): tắt riêng cử chỉ nhấn giữ — `including: .subviews` giữ cú chạm của
    /// `Button` (`.none` sẽ tắt luôn cả nút).
    @ViewBuilder
    internal func dictSegmentButton(
        title: String,
        isSelected: Bool,
        isPinned: Bool,
        onTap: @escaping () -> Void,
        onPin: (() -> Void)? = nil
    ) -> some View {
        Button(action: onTap) {
            // Đang chọn theo kiểu chip đang chọn của app (chữ trắng, nền nhấn mờ, viền nhấn) — màu nhấn người dùng chọn.
            Text(title)
                .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                .foregroundColor(isSelected ? .white : .secondary)
                .frame(width: Self.segmentButtonWidth, height: 28)
                .background(isSelected ? Color.accentColor.opacity(0.25) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isSelected ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Trạng thái ghim đọc qua giá trị của nút (badge ẩn khỏi trợ năng — không thành phần tử rời).
        .accessibilityValue(isPinned ? "Đang ghim mặc định" : "")
        // Ghim kiểu bìa Kệ ở góc trên phải, nhô ra ngoài nút; chữ luôn ở giữa. Nút sau của cặp vẽ sau ⇒ nâng `zIndex`
        // để nền "đang chọn" của nó không phủ lên ghim của nút trước.
        .overlay(alignment: .topTrailing) {
            if isPinned {
                CoverPinBadge(diameter: 15, angle: 20, accessibilityText: "Đang ghim mặc định")
                    .offset(x: 5, y: -7)
                    .accessibilityHidden(true)
            }
        }
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                guard let onPin else { return }
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onPin()
            },
            including: onPin == nil ? .subviews : .all
        )
        .zIndex(isPinned ? 1 : 0)
    }
}
