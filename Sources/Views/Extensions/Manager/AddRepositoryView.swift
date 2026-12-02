import SwiftUI
import UIKit

/// Sheet "Nhập kho tiện ích". Từ 1.3.1209 cao vừa nội dung (`.fittedSheet`, trước là nửa màn từ 1.3.624; vuốt lên được
/// toàn màn); ô có nhãn ở trên kèm bộ nút
/// xoá · sao chép · dán (`TextFieldClipboardButtons`, dán thay cả giá trị). Chỉ còn ô link (1.3.752): tên kho lấy từ
/// `metadata.name` / `metadata.author` của `plugin.json` (`ExtensionRepositoryNaming`).
public struct AddRepositoryView: View {
    @Environment(\.dismiss) internal var dismiss
    @State internal var url = ""

    public var onAdd: (String) -> Void

    public init(onAdd: @escaping (String) -> Void) {
        self.onAdd = onAdd
    }

    public var body: some View {
        NavigationStack {
            Form { Group {
                Section(header: Text("Thông tin kho mới")) {
                    fieldRow("Link plugin.json", placeholder: "https://…/plugin.json", text: $url, keyboard: .URL)
                }
            }.glassSheetRows() }
            .pageTitle("Nhập kho tiện ích")
            // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"). Lần đầu 235
            // (tính theo phần tử): tiêu đề 56 · nhóm "Thông tin kho mới" 35 · hàng ô link 90 (nhãn + nút 20 · 6 · ô nhập 34
            // · lề 8 · lề hàng 22) · lề dưới nhóm 20 · vạch home 34. Số đo lúc bàn phím hiện không ghi; không đổi nấc khi
            // đang mở.
            .fittedSheet("Nhập kho tiện ích", fallbackHeight: 235)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Nhập") {
                        onAdd(url)
                        dismiss()
                    }
                    .headerTextButton()
                    .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }

    /// Nhãn + bộ nút ở trên, ô nhập ở dưới — cùng dáng hàng ở màn "Thông tin plugin.json" (`ExtensionMetadataSection`).
    private func fieldRow(
        _ label: String,
        placeholder: String,
        text: Binding<String>,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Text(label)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Spacer(minLength: 8)
                TextFieldClipboardButtons(text: text)
            }
            TextField(placeholder, text: text)
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
        }
        .padding(.vertical, 4)
    }
}
