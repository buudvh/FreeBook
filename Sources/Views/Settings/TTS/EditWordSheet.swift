import SwiftUI

/// Sheet **sửa một mục từ điển phiên âm** (từ gốc cố định → cách đọc tiếng Việt). Dùng chung cho màn từ điển của
/// NghiTTS (`TTSDictionaryEditView`) và của VieNeu-TTS (`VieNeuJapaneseDictionaryView`); mỗi màn tự ghi qua `onSave`.
///
/// Tách khỏi `TTSDictionaryEditView.swift` ở 1.3.974 (file đó là legacy nhiều type, baseline dòng chỉ được giảm) cùng
/// lúc thêm **dãy chip gợi ý** (anh Bửu: "thêm chip thay thế vào sửa từ trong từ điển phiên âm của vieneu, nghitts"):
/// `TTSReplacementSuggestionSection` chế độ `.phoneticDictionary` — chip **NGI** / **VIE** (cách đọc đang lưu ở hai từ
/// điển, kể cả mục đang sửa: bấm là trả ô về giá trị đã lưu) + **JP** / **EN** (phiên âm tự động). Bấm chip ⇒ điền
/// cách đọc. Khác sheet Thêm từ ở hai chỗ có chủ ý: không nhấn-giữ-để-xoá (đang sửa chính mục đó), và màn VieNeu vẫn
/// có chip EN (người dùng tự chọn cách đọc, không phải thứ bộ phiên âm sẽ tự chọn).
///
/// **Sheet đo trước** (1.3.1199, `.glassPremeasuredSheet`): thân là `VStack` các ô; dải chip là hàng cuộn ngang cao cố
/// định (`TTSReplacementSuggestionSection` kiểu `.singleRow`) ⇒ chip nạp sau khi mở không làm sheet đổi cao.
struct EditWordSheet: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    let key: String
    @State private var value: String
    /// Chip phiên âm của `key` — nạp ngoài main thread bởi `phoneticSuggestions(for:mode:into:)`.
    @State private var suggestions: [TTSPhoneticSuggestion] = []
    let onSave: (String) -> Void

    init(key: String, value: String, onSave: @escaping (String) -> Void) {
        self.key = key
        self._value = State(initialValue: value)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Sửa từ") {
                Button("Lưu") {
                    onSave(value)
                    close()
                }
                .headerTextButton()
                .disabled(value.trimmed.isEmpty)
            }
            GlassSheetSection("Sửa phiên âm") {
                LabeledContent("Từ gốc", value: key)
                    .foregroundStyle(.secondary)
                    .glassSheetCell()
                TextField("Phiên âm tiếng Việt", text: $value)
                    .glassSheetCell()
            }
            TTSReplacementSuggestionSection(mode: .phoneticDictionary, phonetic: suggestions, style: .singleRow) { text, _ in
                value = text
            }
        }
        .glassSheetContentPadding()
        .phoneticSuggestions(for: key, mode: .phoneticDictionary, into: $suggestions)
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
