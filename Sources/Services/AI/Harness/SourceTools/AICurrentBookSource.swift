import Foundation
import SwiftData

/// Truyện đang đọc và tiện ích của nó, chụp lại để chạy ngoài main.
struct AICurrentBookSource: Sendable {
    let bookId: String
    let title: String
    let author: String
    let detailUrl: String
    let host: String?
    let ext: ExtensionExecutionSnapshot

    var context: SourceRuntimeContext {
        SourceRuntimeContext(bookId: bookId, bookUrl: detailUrl, bookName: title, bookAuthor: author)
    }

    static func load(bookId: String) throws -> AICurrentBookSource {
        guard let container = DownloadManager.shared.container else { throw AISourceError("App chưa sẵn sàng, thử lại sau.") }
        guard let book = try AIBookFetcher.book(bookId, in: ModelContext(container)) else {
            throw AISourceError("Truyện này chưa lưu trong máy nên không tải được.")
        }
        guard !book.isLocalBook, !book.detailUrl.isEmpty else {
            throw AISourceError("Truyện nhập từ file, không có nguồn trên mạng.")
        }
        guard BookContentKindResolver.kind(bookId: bookId, packageId: book.extensionPackageId) == .text else {
            throw AISourceError("Chỉ làm được với truyện chữ.")
        }
        guard let ext = ExtensionLibraryRepository.snapshot(packageId: book.extensionPackageId), !ext.localPath.isEmpty else {
            throw AISourceError("Tiện ích của truyện này không còn trong máy.")
        }
        if LegadoSourcePolicy.isLegado(ext), !LegadoSourcePolicy.isRunnable(ext) {
            throw AISourceError("Nguồn \(ext.name) đang tắt.")
        }
        return AICurrentBookSource(
            bookId: bookId,
            title: book.title,
            author: book.author,
            detailUrl: book.detailUrl,
            host: ExtensionHostResolver.nonEmpty(book.host) ?? ExtensionHostResolver.nonEmpty(ext.sourceUrl),
            ext: ExtensionExecutionSnapshot(ext)
        )
    }
}

extension ExtensionExecutionSnapshot {
    init(_ ext: Extension) {
        self.init(
            packageId: ext.packageId, name: ext.name, localPath: ext.localPath,
            downloadUrl: ext.downloadUrl, configJson: ext.configJson
        )
    }
}
