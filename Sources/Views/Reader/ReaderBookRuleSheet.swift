import SwiftUI

/// Hai màn cấu hình rule riêng của truyện mở từ sheet cài đặt (Cài đặt trình đọc, Cài đặt dịch truyện tranh). Cờ do màn đọc
/// giữ **ngoài** sheet cài đặt: sheet đó bị SwiftUI dựng lại (màn đọc vẽ lại vì TTS, dịch…) thì cờ còn nguyên nên sheet con
/// không tự đóng — cùng bẫy với `comicChapterListChildSheet` (1.3.1369).
enum ReaderBookRuleSheet: String, Identifiable {
    case priority
    case tokens

    var id: String { rawValue }
}

extension View {
    /// Gắn ở **gốc** nội dung sheet cài đặt (một view đang trình bày sheet thì không trình bày thêm được sheet thứ hai).
    func readerBookRuleChildSheet(_ item: Binding<ReaderBookRuleSheet?>, bookId: String) -> some View {
        sheet(item: item) { route in
            NavigationStack {
                switch route {
                case .priority: ReaderBookRulePriorityView(bookId: bookId)
                case .tokens: ReaderBookTokenSettingsView(bookId: bookId)
                }
            }
            .presentationDragIndicator(.visible)
        }
    }
}
