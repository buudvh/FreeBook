import SwiftUI

/// Tab "Trí nhớ tổng": quy tắc nạp vào mọi cuộc chat của mọi truyện.
struct BookAIGlobalMemoryForm: View {
    @Binding var text: String

    var body: some View {
        Form { Group {
            Section {
                HStack(spacing: 8) {
                    Spacer()
                    Button { ClipboardCopier.copy(text) } label: {
                        AppGlyph.copy.image(size: 15)
                            .frame(width: 36, height: 32)
                            .contentShape(Rectangle())
                    }
                    .disabled(text.isEmpty)
                    .accessibilityLabel("Sao chép")
                    Button(action: paste) {
                        AppGlyph.paste.image(size: 15)
                            .frame(width: 36, height: 32)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Dán vào cuối")
                }
                .buttonStyle(.borderless)
                TextEditor(text: $text)
                    .frame(minHeight: 220)
                    .font(.system(size: 13, design: .monospaced))
            } header: {
                SectionHelpHeader("Quy tắc AI dùng chung", paragraphs: [
                    "Nội dung này được dùng chung cho tất cả các truyện. Mặc định chứa quy tắc lọc tên riêng."
                ])
            }
            Section {
                Button {
                    text = BookAIMemoryStore.shared.resetGlobalMemoryToDefault()
                } label: {
                    Label("Khôi phục quy tắc lọc tên mặc định", systemImage: "arrow.counterclockwise")
                }
            }
        }.glassSheetRows() }
    }

    private func paste() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty else { return }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? clip : "\(text)\n\(clip)"
    }
}
