import Foundation

@available(iOS 17.0, *)
public struct SearchChapterDTO: Sendable {
    public let index: Int
    public let title: String
    public let url: String
    public let isCached: Bool
    public let access: ChapterAccess

    public init(index: Int, title: String, url: String, isCached: Bool, access: ChapterAccess = .free) {
        self.index = index
        self.title = title
        self.url = url
        self.isCached = isCached
        self.access = access
    }
}
