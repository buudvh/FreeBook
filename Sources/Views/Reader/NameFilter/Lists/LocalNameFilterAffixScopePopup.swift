import SwiftUI

/// Hộp **chọn nơi lưu** khi bấm "Thêm" ở màn Thêm tiền tố / hậu tố mở từ một truyện (1.3.1188, anh Bửu: "bỏ R/C trên thêm
/// hậu tố tiền tố, khi nhấn nút thêm hãy hiển thị popup lưu riêng chung để người dùng chọn"; duyệt mockup B — hộp giữa màn).
/// Thay cụm R | C cuối hàng aa…AA của màn Thêm (màn **Sửa** mục có sẵn vẫn giữ cụm đó để chuyển C ↔ R).
///
/// - Hai hàng "Lưu riêng truyện này" (nhãn **R** đỏ) / "Lưu chung (mọi truyện)" (nhãn **C** xám) + "Huỷ"; chạm ra ngoài
///   thẻ ⇒ huỷ. Phạm vi nào đã có chữ đó cùng loại ⇒ hàng ghi "Đã có: … · sẽ cập nhật nghĩa, vị trí" và **vẫn bấm được**
///   (2026-12-07, anh Bửu: lưu lại chữ đã có là sửa nghĩa / vị trí, không được chặn — trước đó hàng mờ, không bấm được).
/// - Vẽ **trong** màn Thêm (`.overlay` của `LocalNameFilterSuffixEditorSheet`), không trình bày thêm lớp nào: màn Thêm đã là
///   sheet lớp hai trên màn Sửa từ, lớp ba từng "hiện rồi tự đóng" (1.3.1176). Thẻ tông tối cục bộ như `DataImportModePopup`.
struct LocalNameFilterAffixScopePopup: View {
    typealias Scope = LocalNameFilterAffixListStore.Scope

    /// "Lưu hậu tố 长老".
    let title: String
    /// "trưởng lão · Nhân danh".
    let subtitle: String
    /// Ghi chú dưới hàng của phạm vi đó (đã có chữ cùng loại ⇒ lưu là cập nhật); `nil` = chưa có.
    let bookNote: String?
    let commonNote: String?
    let onChoose: (Scope) -> Void
    let onCancel: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black
                .opacity(appeared ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onCancel)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Huỷ")

            card
                .frame(maxWidth: 300)
                .padding(.horizontal, 24)
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.18)) { appeared = true }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title)
                .font(.headline)
                .lineLimit(2)
            Text(verbatim: subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .padding(.bottom, 4)
            option(.book, badge: "R", badgeColor: .red, label: "Lưu riêng truyện này", note: bookNote)
            option(.common, badge: "C", badgeColor: .gray, label: "Lưu chung (mọi truyện)", note: commonNote)
            Button(action: onCancel) {
                Text("Huỷ")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background { DrawerGlassSheetBackground() }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .environment(\.colorScheme, .dark)
        // Chạm trong thẻ không rơi xuống lớp tối bên dưới.
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {}
    }

    private func option(_ scope: Scope, badge: String, badgeColor: Color, label: String, note: String?) -> some View {
        Button {
            onChoose(scope)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Text(verbatim: badge)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(badgeColor)
                    .frame(width: 22, height: 20)
                    .background(badgeColor.opacity(0.2), in: RoundedRectangle(cornerRadius: 5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    if let note {
                        Text(verbatim: note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.4), lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(note ?? "")
    }
}
