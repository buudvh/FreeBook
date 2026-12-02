import SwiftUI

/// Thẻ của popup **chọn nơi lưu** giữa màn (1.3.1210, anh Bửu: "mình vẫn muốn kiểu bấm lưu sẽ hiện option lưu hơn",
/// "hiển thị kiểu popup như nhập file đi" — duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2). Cùng dáng
/// `DataImportModePopup` (popup chọn cách nhập): lớp tối phủ cả màn, thẻ giữa màn gồm tiêu đề, dòng tóm tắt thứ sắp lưu
/// (icon + chữ), các hàng radio mỗi hàng một dòng mô tả, nút lưu nền đặc ở cuối; chạm ra ngoài thẻ ⇒ huỷ (không có nút
/// Huỷ). Trình bày qua `.saveChoicePopup(...)` (`SaveChoicePopupModifier`) — đừng dựng view này trực tiếp.
///
/// Dùng ở các màn thêm / sửa vẽ lại theo khuôn panel Dịch (nút "Lưu" ở hàng cuối): Thêm thay thế TTS (riêng / chung), Thêm
/// / Sửa rule dịch (ba bộ; sửa mà đổi mẫu ⇒ thay / lưu thêm), và **chọn nhiều** (`allowsMultiple`, 1.3.1211 — anh Bửu: "popup
/// lưu phiên âm, cho chọn nhiều option"): Thêm từ phiên âm (mọi từ điển phiên âm; ô vuông + "Chọn hết", không chọn gì ⇒ nút
/// mờ).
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
    let allowsMultiple: Bool
    let confirmTitle: String
    let confirmSystemImage: String
    let onConfirm: (Set<String>) -> Void
    let onCancel: () -> Void

    @State private var selection: Set<String>
    @State private var appeared = false

    /// Quá ngần này hàng ⇒ danh sách cuộn trong thẻ (từ điển phiên âm có thêm một hàng mỗi TTS tiện ích).
    private static let scrollThreshold = 6

    init(
        title: String,
        message: String,
        messageSystemImage: String,
        choices: [Choice],
        initialIDs: Set<String>,
        allowsMultiple: Bool,
        confirmTitle: String,
        confirmSystemImage: String,
        onConfirm: @escaping (Set<String>) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.messageSystemImage = messageSystemImage
        self.choices = choices
        self.allowsMultiple = allowsMultiple
        self.confirmTitle = confirmTitle
        self.confirmSystemImage = confirmSystemImage
        self.onConfirm = onConfirm
        self.onCancel = onCancel
        let enabledIDs = Set(choices.filter(\.isEnabled).map(\.id))
        let wanted = initialIDs.intersection(enabledIDs)
        if allowsMultiple {
            _selection = State(initialValue: wanted)
        } else {
            let start = choices.first { wanted.contains($0.id) }?.id
                ?? choices.first(where: \.isEnabled)?.id ?? choices.first?.id ?? ""
            _selection = State(initialValue: [start])
        }
    }

    private var enabledIDs: Set<String> {
        Set(choices.filter(\.isEnabled).map(\.id))
    }

    private var canConfirm: Bool {
        !selection.intersection(enabledIDs).isEmpty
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
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                Spacer(minLength: 4)
                if allowsMultiple {
                    let allSelected = enabledIDs.isSubset(of: selection)
                    Button(allSelected ? "Bỏ chọn hết" : "Chọn hết") {
                        selection = allSelected ? [] : enabledIDs
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.accentColor)
                }
            }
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

            if choices.count > Self.scrollThreshold {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) { choiceRows }
                }
                .frame(maxHeight: 380)
            } else {
                choiceRows
            }

            Button {
                onConfirm(selection.intersection(enabledIDs))
            } label: {
                Label(confirmTitle, systemImage: confirmSystemImage)
            }
            .buttonStyle(.appFilled)
            .disabled(!canConfirm)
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

    @ViewBuilder
    private var choiceRows: some View {
        ForEach(choices) { choice in
            Divider().opacity(0.6)
            choiceRow(choice)
        }
    }

    private func choiceRow(_ choice: Choice) -> some View {
        let isSelected = selection.contains(choice.id)
        let icon = allowsMultiple
            ? (isSelected ? "checkmark.square.fill" : "square")
            : (isSelected ? "largecircle.fill.circle" : "circle")
        return Button {
            if !allowsMultiple {
                selection = [choice.id]
            } else if isSelected {
                selection.remove(choice.id)
            } else {
                selection.insert(choice.id)
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon)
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
