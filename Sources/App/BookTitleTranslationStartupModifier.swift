import SwiftUI
import SwiftData

/// Dịch `titleTrans` / `authorTrans` của truyện chưa có bản dịch: mỗi lần mở app sau khi từ điển nạp xong, và ngay khi
/// VietPhrase / Phiên âm vừa có giữa phiên (tải mặc định, nhập file) — `isInitialized` chỉ đổi một lần nên không đủ.
struct BookTitleTranslationStartupModifier: ViewModifier {
    let container: ModelContainer
    @ObservedObject private var manager = TranslationManager.shared

    /// Gộp các cờ đổi liền nhau trong một lượt nạp thành một lượt dịch.
    private static let settleNanoseconds: UInt64 = 500_000_000

    private var dictionaryState: [Bool] {
        [manager.isInitialized, manager.isVietPhraseLoaded, manager.isPhienAmLoaded]
    }

    func body(content: Content) -> some View {
        content.task(id: dictionaryState) {
            guard manager.isInitialized, manager.isVietPhraseLoaded else { return }
            try? await Task.sleep(nanoseconds: Self.settleNanoseconds)
            guard !Task.isCancelled else { return }
            await BookTitleTranslationMigrator.runIfNeeded(container: container)
        }
    }
}

extension View {
    func bookTitleTranslationStartup(container: ModelContainer) -> some View {
        modifier(BookTitleTranslationStartupModifier(container: container))
    }
}
