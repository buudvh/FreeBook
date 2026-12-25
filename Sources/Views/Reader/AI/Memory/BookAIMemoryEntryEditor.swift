import SwiftUI

/// Trang thêm / sửa một mục ghi nhớ. Câu trích do AI ghi chỉ xem, không sửa: sửa được thì nó không còn là dẫn chứng.
struct BookAIMemoryEntryEditor: View {
    let original: BookAIMemoryEntry?
    let onSave: (BookAIMemoryEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var kind: BookAIMemoryEntry.Kind
    @State private var subject: String
    @State private var text: String

    init(entry: BookAIMemoryEntry?, onSave: @escaping (BookAIMemoryEntry) -> Void) {
        self.original = entry
        self.onSave = onSave
        _kind = State(initialValue: entry?.kind ?? .note)
        _subject = State(initialValue: entry?.subject ?? "")
        _text = State(initialValue: entry?.text ?? "")
    }

    var body: some View {
        Form { Group {
            Section {
                Picker("Loại", selection: $kind) {
                    ForEach(BookAIMemoryEntry.Kind.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                TextField("Tên nhân vật hoặc chủ đề", text: $subject)
            }
            Section("Nội dung") {
                TextEditor(text: $text)
                    .frame(minHeight: 140)
            }
            if let original, !original.quote.isEmpty {
                Section("Câu trích") {
                    Text("“\(original.quote)”")
                        .foregroundColor(.secondary)
                }
            }
        }.glassSheetRows() }
        .backPageTitle(original == nil ? "Thêm ghi nhớ" : "Sửa ghi nhớ")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Lưu", action: save)
                    .headerTextButton()
                    .disabled(cleaned(text).isEmpty)
            }
        }
    }

    private func save() {
        var entry = original ?? BookAIMemoryEntry(kind: kind, subject: "", text: "")
        entry.kind = kind
        entry.subject = cleaned(subject)
        entry.text = cleaned(text)
        onSave(entry)
        dismiss()
    }

    private func cleaned(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
