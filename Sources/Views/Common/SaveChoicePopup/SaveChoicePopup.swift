import SwiftUI

/// Thẻ của popup **chọn nơi lưu** giữa màn (1.3.1210, anh Bửu: "mình vẫn muốn kiểu bấm lưu sẽ hiện option lưu hơn",
/// "hiển thị kiểu popup như nhập file đi" — duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2). Cùng dáng
/// `DataImportModePopup` (popup chọn cách nhập): lớp tối phủ cả màn, thẻ giữa màn gồm tiêu đề, dòng tóm tắt thứ sắp lưu
/// (icon + chữ), các hàng radio mỗi hàng một dòng mô tả, nút lưu nền đặc ở cuối; chạm ra ngoài thẻ ⇒ huỷ (không có nút
/// Huỷ). Trình bày qua `.saveChoicePopup(...)` (`SaveChoicePopupModifier`) — đừng dựng view này trực tiếp.
///
/// Dùng ở các màn thêm / sửa vẽ lại theo khuôn panel Dịch (nút "Lưu" ở hàng cuối): Thêm thay thế TTS (riêng / chung), Thêm
/// / Sửa từ phiên âm (NghiTTS / VieNeu-TTS / vtts / tất cả), Thêm / Sửa rule dịch (ba bộ; sửa mà đổi mẫu ⇒ thay / lưu thêm).
struct SaveChoicePopup: View {
    /// Một lựa chọn: `id` do chỗ gọi đặt (trả lại ở `onConfirm`), tên + một dòng mô tả.
    struct Choice: Identifiable, Hashable {
        let id: String
        let title: String
        let detail: String
        /// `false` ⇒ hàng mờ, không chọn được (vd "Riêng truyện" khi không có truyện).
        var isEnabled = true
    }

    let title: String
    /// Dòng tóm tắt dưới tiêu đề (vd "Garos ⇒ Ga rốt"); rỗng ⇒ "Chọn nơi lưu".
    let message: String
    let messageSystemImage: String
    let choices: [Choice]
    let confirmTitle: String
    let confirmSystemImage: String
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @State private var selection: String
    @State private var appeared = false

    init(
        title: String,
        message: String,
        messageSystemImage: String,
        choices: [Choice],
        initialID: String?,
        confirmTitle: String,
        confirmSystemImage: String,
        onConfirm: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.messageSystemImage = messageSystemImage
        self.choices = choices
        self.confirmTitle = confirmTitle
        self.confirmSystemImage = confirmSystemImage
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        let enabled = choices.filter(\.isEnabled)
        let start = enabled.first { $0.id == initialID }?.id ?? enabled.first?.id ?? choices.first?.id ?? ""
        _selection = State(initialValue: start)
    }

    var body: some View {
        ZStack {
            Color.black
                .opacity(appeared ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onCancel)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Đóng")

            card
                .frame(maxWidth: 320)
                .padding(.horizontal, 24)
                .scaleEffect(appeared ? 1 : 0.94)
                .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.18)) { appeared = true }
        }
        .appAccentTint()
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.headline)
                .lineLimit(2)
            Group {
                if message.isEmpty {
                    Text("Chọn nơi lưu")
                } else {
                    Label {
                        Text(message)
                            .lineLimit(2)
                            .truncationMode(.middle)
                    } icon: {
                        Image(systemName: messageSystemImage)
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.top, 2)
            .padding(.bottom, 6)

            ForEach(choices) { choice in
                Divider().opacity(0.6)
                choiceRow(choice)
            }

            Button {
                onConfirm(selection)
            } label: {
                Label(confirmTitle, systemImage: confirmSystemImage)
            }
            .buttonStyle(.appFilled)
            .disabled(!choices.contains { $0.id == selection && $0.isEnabled })
            .padding(.top, 12)
        }
        .padding(16)
        .background { DrawerGlassSheetBackground() }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .environment(\.colorScheme, .dark)
        // Chạm trong thẻ không rơi xuống lớp tối bên dưới.
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {}
    }

    private func choiceRow(_ choice: Choice) -> some View {
        let isSelected = selection == choice.id
        return Button {
            selection = choice.id
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(choice.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(choice.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!choice.isEnabled)
        .opacity(choice.isEnabled ? 1 : 0.4)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
