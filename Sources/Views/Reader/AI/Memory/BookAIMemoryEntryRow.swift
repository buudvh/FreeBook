import SwiftUI

/// Một mục ghi nhớ: loại, chủ đề, nội dung, và câu trích + chương (chạm để mở) khi có.
struct BookAIMemoryEntryRow: View {
    let entry: BookAIMemoryEntry
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onOpenChapter: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(entry.kind.title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(color)
                Text(entry.subject)
                    .font(.callout.weight(.semibold))
                    .lineLimit(2)
                Spacer(minLength: 0)
                iconButton("pencil", label: "Sửa", color: .secondary, action: onEdit)
                iconButton("trash", label: "Xoá", color: .red, action: onDelete)
            }
            Text(entry.text)
                .font(.subheadline)
            if let index = entry.chapterIndex {
                Button { onOpenChapter(index) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        if !entry.quote.isEmpty {
                            Text("“\(entry.quote)”").foregroundColor(.secondary)
                        }
                        Text("Chương \(index + 1), mở xem").foregroundColor(.blue)
                    }
                    .font(.footnote)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 4)
    }

    private func iconButton(_ name: String, label: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .foregroundColor(color)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(label) \(entry.subject)")
    }

    private var color: Color {
        switch entry.kind {
        case .character: return .purple
        case .relation: return .blue
        case .mystery: return .orange
        case .note: return .secondary
        }
    }
}
