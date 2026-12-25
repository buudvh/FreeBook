import Foundation

/// Một kết quả AI tìm được bằng tiện ích (truyện, phim, bài viết, bộ name). AI chỉ nhận `id` ngắn; link thật app tự giữ
/// trong `AIToolStep.items`, nên AI không thể tự bịa ra địa chỉ để app mở.
public struct AISourceItem: Identifiable, Codable, Sendable, Hashable {
    /// Link bấm mở trong câu trả lời: `[Tên truyện](tcc-book:<id>)`.
    static let scheme = "tcc-book"

    public let id: String
    public let packageId: String
    public let sourceName: String
    /// Khoá nhóm loại (`ExtensionFilterGroups`): novel, comic, video, audio, forum, news, name.
    public let group: String
    /// `type` thô của item: quyết định mở thẳng màn nào (`ContentDetailRouter`).
    public let itemType: String
    public let name: String
    public let author: String
    public let link: String
    public let host: String
    public let cover: String

    init(result: ExtensionItemResult, packageId: String, sourceName: String, group: String) {
        // Cùng tiện ích + cùng link ⇒ cùng id, kể cả khi tìm lại ở câu hỏi sau.
        id = String("\(packageId)|\(result.link)".sha256().prefix(8))
        self.packageId = packageId
        self.sourceName = sourceName
        self.group = group
        itemType = result.type
        name = result.name
        author = result.author
        link = result.link
        host = result.host
        cover = result.cover
    }

    /// Truyện do công cụ tiện ích đưa ra, mở bằng tiện ích đã cài nhận link của nó.
    init(book: AIExtensionToolReply.Book, ext: Extension) {
        id = String("\(ext.packageId)|\(book.link)".sha256().prefix(8))
        packageId = ext.packageId
        sourceName = ext.name
        group = ExtensionFilterGroups.typeGroup(for: ext.type)
        itemType = ""
        name = book.title
        author = book.author
        link = book.link
        host = ""
        cover = book.cover
    }

    static func id(from url: URL) -> String? {
        guard url.scheme == scheme else { return nil }
        return String(url.absoluteString.dropFirst(scheme.count + 1))
    }
}
