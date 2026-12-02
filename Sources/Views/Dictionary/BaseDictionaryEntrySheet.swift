import SwiftUI

/// Sheet thêm **một** mục của từ điển gốc PhienAm hoặc Pronouns, và sửa mục PhienAm (`BaseDictionaryListView`; sửa mục
/// Pronouns dùng màn Sửa từ của VP `DictEntryEditSheet` từ 1.3.1067): hai ô Từ gốc + Nghĩa,
/// nút "Lưu" chữ ở header. Không có nút chỉ để đóng (vuốt xuống); đã gõ dở thì vuốt xuống hỏi bỏ thay đổi.
/// **Sheet đo trước** (1.3.1197): "Thêm mục" mở bằng `.glassPremeasuredSheet`; "Sửa mục" vẫn là `.sheet` (dùng chung chỗ
/// trình bày với màn Sửa từ của Pronouns) nên thân `VStack` gắn thêm `.premeasuredFallbackFitted` cho đường đó.
struct BaseDictionaryEntrySheet: View {
    let title: String
    let originalKey: String
    let originalValue: String
    let onSave: (_ key: String, _ value: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @State private var key: String
    @State private var value: String

    init(title: String, originalKey: String = "", originalValue: String = "", onSave: @escaping (String, String) -> Void) {
        self.title = title
        self.originalKey = originalKey
        self.originalValue = originalValue
        self.onSave = onSave
        _key = State(initialValue: originalKey)
        _value = State(initialValue: originalValue)
    }

    private var trimmedKey: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var trimmedValue: String { value.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmedKey.isEmpty && !trimmedValue.isEmpty && !trimmedKey.contains("=") }
    private var isDirty: Bool { key != originalKey || value != originalValue }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar(title) {
                Button("Lưu") {
                    onSave(trimmedKey, trimmedValue)
                    close()
                }
                .headerTextButton()
                .disabled(!canSave)
            }
            GlassSheetSection("Từ gốc") {
                TextField("Chữ Trung", text: $key)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .glassSheetCell()
            }
            GlassSheetSection("Nghĩa") {
                TextField("Nghĩa", text: $value, axis: .vertical)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .glassSheetCell()
            }
        }
        .glassSheetContentPadding()
        .premeasuredFallbackFitted("Mục từ điển gốc")
        .presentationDragIndicator(.visible)
        .confirmDiscardOnSwipe(isDirty: isDirty)
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
