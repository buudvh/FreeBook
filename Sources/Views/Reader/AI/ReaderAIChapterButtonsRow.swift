import SwiftUI

/// Nút "Mở chương N" dưới câu trả lời có nhắc chương (`AIChapterLink`), tối đa ba chương đầu; các chương khác vẫn chạm
/// được ngay trong chữ.
struct ReaderAIChapterButtonsRow: View {
    let content: String
    let onOpen: (Int) -> Void

    var body: some View {
        let chapters = AIChapterLink.chapterIndices(in: content).prefix(3)
        if !chapters.isEmpty {
            HStack(spacing: 8) {
                ForEach(Array(chapters), id: \.self) { index in
                    Button { onOpen(index) } label: {
                        Label("Mở chương \(index + 1)", systemImage: "book")
                            .font(.footnote)
                            .foregroundColor(.blue)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(Color(uiColor: .tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
