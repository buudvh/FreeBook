import SwiftUI

/// Thẻ gợi ý ở đáy Reader khi mở lại truyện đã bỏ từ `minimumDays` ngày. Chỉ mời, không gọi AI; đóng rồi thì thôi cho tới
/// lần mở Reader sau.
struct BookRecapPromptCard: View {
    static let minimumDays = 7

    let daysAway: Int
    let onOpen: () -> Void
    let onClose: () -> Void

    /// Số ngày đã bỏ truyện, `nil` ⇒ chưa đủ lâu để gợi ý.
    static func daysAway(since lastRead: Date, now: Date = Date()) -> Int? {
        let days = Calendar.current.dateComponents([.day], from: lastRead, to: now).day ?? 0
        return days >= minimumDays ? days : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Lâu rồi anh chưa đọc truyện này")
                        .font(.headline)
                    Text("Lần cuối cách đây \(daysAway) ngày.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44, alignment: .topTrailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Đóng gợi ý")
            }
            Button(action: onOpen) { Label("Trước đó có gì?", systemImage: "sparkles") }
                .buttonStyle(.appFilled)
        }
        .padding(16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, 12)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
