import Foundation
import SwiftData

/// Tra một truyện theo `bookId` cho các công cụ của AI.
enum AIBookFetcher {
    static func book(_ bookId: String, in context: ModelContext) throws -> Book? {
        let targetBookId = bookId
        var descriptor = FetchDescriptor<Book>(predicate: #Predicate<Book> { $0.bookId == targetBookId })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}
