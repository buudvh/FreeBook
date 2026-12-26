import SwiftUI

/// Màn "Trước đó có gì?": tóm tắt phần ngay trước chỗ đang đọc. Mở màn là gọi AI (người dùng vừa bấm nút), trừ khi đã có
/// kết quả của đúng chỗ này.
struct BookRecapView: View {
    let request: BookRecapRequest
    /// Mở từ Kệ ⇒ "Đọc tiếp" phải mở Reader; mở trong Reader thì chỉ cần đóng sheet.
    let opensReader: Bool
    /// Chỉ số chương cần mở sau khi đóng, `nil` ⇒ chỉ đóng.
    let onClose: (Int?) -> Void

    private var store: BookRecapStore { .shared }

    var body: some View {
        let phase = store.phase(bookId: request.bookId, chapterIndex: request.chapterIndex)
        NavigationStack {
            Form { Group {
                switch phase {
                case .done(let recap): result(recap)
                case .failed(let message): failure(message)
                case .running, nil: running
                }
            }.glassSheetRows() }
            .pageTitle("Trước đó có gì?")
            .toolbar {
                if case .done? = phase {
                    ToolbarItem(placement: .topBarTrailing) { regenerateButton }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Đọc tiếp") { onClose(opensReader ? request.chapterIndex : nil) }
                    .buttonStyle(.appFilled)
                    .padding(.horizontal, HeaderMetrics.horizontalMargin)
                    .padding(.vertical, 10)
            }
        }
        .onAppear { store.startIfNeeded(request) }
    }

    private var regenerateButton: some View {
        Button { store.start(request) } label: {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Tạo lại")
    }

    // MARK: - Trạng thái

    private var running: some View {
        Section {
            HStack(spacing: 12) {
                ProgressView()
                Text("AI đang đọc lại các chương ngay trước chỗ anh dừng…")
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
        }
    }

    private func failure(_ message: String) -> some View {
        Section {
            Text(message)
            Button("Thử lại") { store.start(request) }
        }
    }

    @ViewBuilder
    private func result(_ recap: BookRecap) -> some View {
        Section {
            if recap.plainText.isEmpty {
                items(recap.recent)
            } else {
                AIMarkdownMessageView(content: recap.plainText, isUser: false)
            }
        } header: {
            VStack(alignment: .leading, spacing: 12) {
                Text(scope(recap))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if !recap.recent.isEmpty { Text("Vừa xảy ra") }
            }
            .textCase(nil)
        }
        if !recap.people.isEmpty {
            Section(header: Text("Người cần nhớ")) { items(recap.people) }
        }
        if !recap.unresolved.isEmpty {
            Section(header: Text("Còn bỏ ngỏ")) { items(recap.unresolved) }
        }
    }

    private func scope(_ recap: BookRecap) -> String {
        let place = request.chapterTitle.isEmpty ? "chương \(request.chapterIndex + 1)" : request.chapterTitle
        let source = recap.chapterCount > 0 ? "AI đọc \(recap.chapterCount) chương ngay trước đó." : "Lấy từ trí nhớ AI của truyện."
        return "Tính tới \(place). Không có gì ở các chương sau. \(source)"
    }

    private func items(_ items: [BookRecap.Item]) -> some View {
        ForEach(items) { item in
            VStack(alignment: .leading, spacing: 4) {
                if !item.name.isEmpty { Text(item.name).fontWeight(.semibold) }
                Text(item.text)
                if let index = item.chapterIndex {
                    Button("Chương \(index + 1)") { onClose(index) }
                        .font(.subheadline)
                        .buttonStyle(.borderless)
                        .accessibilityHint("Mở chương này")
                }
            }
            .padding(.vertical, 2)
        }
    }
}
