import SwiftUI

/// Bảng gợi ý lệnh nhanh nổi ngay trên ô nhập khi gõ "/" (mockup khung 5) — vẽ đè lên khung chat nên bố cục không xê dịch.
struct ReaderAISlashSuggestionsCard: View {
    let suggestions: [AIQuickCommand.Suggestion]
    let onSelect: (AIQuickCommand.Suggestion) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(suggestions) { item in
                Button { onSelect(item) } label: {
                    HStack(spacing: 12) {
                        Text(item.keyword)
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundColor(.purple)
                            .frame(width: 64, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(.primary)
                            Text(item.detail)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if item.id != suggestions.last?.id {
                    Divider().padding(.leading, 14)
                }
            }
        }
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        .padding(.horizontal, 12)
    }
}
