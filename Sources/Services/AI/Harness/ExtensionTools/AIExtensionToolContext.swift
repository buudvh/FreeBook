import Foundation
import SwiftData

/// Tham số thứ hai của `execute(input, context)`: chỉ có những phần tiện ích được phép dùng.
enum AIExtensionToolContext {
    /// Truyện và chỗ đang đọc lúc hỏi. Script không bao giờ nhận chương phía sau.
    struct Position: Sendable {
        let bookId: String
        let chapterIndex: Int
        let convertsTraditional: Bool
    }

    private static let maxNames = 2_000

    static func make(granted: Set<AIExtensionToolNeed>, position: Position?) async -> [String: Any] {
        guard let position else { return [:] }
        var context: [String: Any] = [:]
        if granted.contains(.book), let book = bookInfo(position) { context["book"] = book }
        if granted.contains(.chapter), let text = await AIBookDataInspector.shared.readRawChapterContent(
            bookId: position.bookId, chapterIndex: position.chapterIndex, convertsTraditional: position.convertsTraditional
        ) {
            context["chapter"] = ["number": position.chapterIndex + 1, "text": text] as [String: Any]
        }
        if granted.contains(.names) {
            context["names"] = AIBookDataInspector.shared.fetchBookDictionaryValues(bookId: position.bookId).names
                .sorted { $0.key < $1.key }.prefix(maxNames).map { ["chinese": $0.key, "vietnamese": $0.value] }
        }
        return context
    }

    private static func bookInfo(_ position: Position) -> [String: Any]? {
        guard let container = DownloadManager.shared.container,
              let book = try? AIBookFetcher.book(position.bookId, in: ModelContext(container)) else { return nil }
        return [
            "title": book.title,
            "author": book.author,
            "source": ExtensionLibraryRepository.snapshot(packageId: book.extensionPackageId)?.name ?? "",
            "chapter": position.chapterIndex + 1
        ]
    }
}
