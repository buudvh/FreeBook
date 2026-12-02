import SwiftUI

/// Sheet "Nhập nguồn từ URL" của tab Nguồn Legado (1.3.624, thay alert có ô nhập).
///
/// - **Sheet đo trước** (1.3.1197, `.glassPremeasuredSheet`): cao vừa nội dung ngay lần đầu; thân là `VStack` các ô.
/// - Ô URL có bộ nút xoá · sao chép · dán ở trên (`TextFieldClipboardButtons`).
/// - Giải thích nằm trong nút "?" của tiêu đề.
///
/// Sheet chỉ sửa `url` (`LegadoSourceTabState.urlInput`), bấm "Nhập" thì gọi `onConfirm` rồi tự đóng. Việc tải và
/// nhập do `RepositoryManagerView+LegadoMenu` chạy ở `onDismiss` của sheet, qua `LegadoSourceCoordinator` như thời còn
/// alert.
struct LegadoURLImportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @Binding var url: String
    let onConfirm: () -> Void

    private var trimmedURL: String {
        url.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Nhập nguồn từ URL") {
                Button("Nhập") {
                    onConfirm()
                    close()
                }
                .headerTextButton()
                .disabled(trimmedURL.isEmpty)
            }
            GlassSheetSection {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        Text("URL")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Spacer(minLength: 8)
                        TextFieldClipboardButtons(text: $url)
                    }
                    TextField("https://…/nguon.json", text: $url)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textFieldStyle(.roundedBorder)
                }
                .glassSheetCell()
            } header: {
                SectionHelpHeader(
                    "Tệp JSON nguồn",
                    paragraphs: ["URL của tệp JSON chứa **một nguồn** hoặc **mảng nguồn** Legado."]
                )
            }
        }
        .glassSheetContentPadding()
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
