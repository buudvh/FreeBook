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
/// **Sheet đo trước** (1.3.1199, `.glassPremeasuredSheet`): thân là `VStack` các thẻ, hàng chip cao cố định ⇒ chip nạp sau
/// khi mở không làm sheet đổi cao.
///
/// **Bố cục thẻ kiểu panel Dịch** (1.3.1210, anh Bửu duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2 — "Thêm
/// vẽ lại màn edit"): header "Sửa từ" + ⧉ chép từ gốc, thẻ "Từ gốc" (chỉ đọc), thẻ phiên âm 2 dòng (dán / xoá luôn có
/// mặt), hàng "Gợi ý" (`TTSReplacementSuggestionSection` kiểu `.labeledRow`), dòng trạng thái giữ chỗ, hàng cuối nút "Lưu"
/// gọn — lưu thẳng vào từ điển đang mở (sửa một mục có sẵn, không có gì để chọn nên không popup như màn Thêm).
struct EditWordSheet: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    let key: String
    private let originalValue: String
    @State private var value: String
    /// Chip phiên âm của `key` — nạp ngoài main thread bởi `phoneticSuggestions(for:mode:into:)`.
    @State private var suggestions: [TTSPhoneticSuggestion] = []
    let onSave: (String) -> Void

    init(key: String, value: String, onSave: @escaping (String) -> Void) {
        self.key = key
        self.originalValue = value
        self._value = State(initialValue: value)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GlassSheetTitleBar("Sửa từ") {
                DefinitionCopyButton(text: key, accessibilityLabel: "Chép từ gốc")
            }
            keyCard
            DefinitionTextCard(placeholder: "Phiên âm tiếng Việt", text: $value)
            TTSReplacementSuggestionSection(mode: .phoneticDictionary, phonetic: suggestions, style: .labeledRow) { text, _ in
                value = text
            }
            DefinitionStatusLine(text: statusText, systemImage: "")
            DefinitionFooterBar(title: "Lưu", isEnabled: !value.trimmed.isEmpty) {
                onSave(value)
                close()
            }
        }
        .glassSheetContentPadding()
        .phoneticSuggestions(for: key, mode: .phoneticDictionary, into: $suggestions)
    }

    private var keyCard: some View {
        HStack(spacing: 2) {
            Text("Từ gốc")
                .definitionRowLabel()
            Text(key)
                .font(.system(size: 17))
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 11)
        .frame(height: 44)
        .definitionCard()
    }

    /// Một câu giữ chỗ: nhắc nhập > "Chưa đổi" > "Đọc X thành …".
    private var statusText: String {
        let trimmed = value.trimmed
        if trimmed.isEmpty { return "Nhập phiên âm tiếng Việt, hoặc chạm chip gợi ý" }
        if trimmed == originalValue.trimmed { return "Chưa đổi — đang đọc \(key) thành “\(trimmed)”" }
        return "Đọc \(key) thành “\(trimmed)”"
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
