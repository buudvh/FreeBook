import SwiftData
import SwiftUI

/// Trình bày `BookCoverChangePopup`: `fullScreenCover` nền trong, mở / đóng không hiệu ứng trượt — cùng cơ chế
/// `SaveChoicePopupModifier`. Gắn ở **gốc** `body` của sheet. `book == nil` (truyện chưa lưu) ⇒ không bao giờ mở.
struct BookCoverChangePopupModifier: ViewModifier {
    @Binding var isPresented: Bool
    let book: Book?

    @Environment(\.modelContext) private var modelContext
    @State private var coverShown = false

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { _, shown in
                guard shown != coverShown else { return }
                Self.withoutAnimation { coverShown = shown }
            }
            .fullScreenCover(isPresented: $coverShown, onDismiss: { isPresented = false }) {
                if let book {
                    BookCoverChangePopup(book: book) {
                        Self.withoutAnimation { coverShown = false }
                    }
                    .modelContext(modelContext)
                    .presentationBackground(.clear)
                }
            }
    }

    private static func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }
}

extension View {
    func bookCoverChangePopup(isPresented: Binding<Bool>, book: Book?) -> some View {
        modifier(BookCoverChangePopupModifier(isPresented: isPresented, book: book))
    }
}
