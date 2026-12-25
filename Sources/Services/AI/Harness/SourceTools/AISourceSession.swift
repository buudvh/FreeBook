import Foundation

/// Sổ của **một câu hỏi** khi AI dùng tiện ích: các kết quả đã tìm được, số chương đã tự tải, các tiện ích đã gọi. Chặn
/// giới hạn ở đây nên AI gọi bao nhiêu lần cũng không vượt được.
final class AISourceSession: @unchecked Sendable {
    /// Số chương tự tải để trả lời một câu hỏi (không tính chương người đọc nhờ tải).
    static let maxAutoDownloads = 5
    static let maxExtensions = 5
    /// Số lần chạy công cụ của tiện ích loại `tool` cho một câu hỏi.
    static let maxExtensionToolCalls = 6

    /// Câu hỏi của người đọc: tiện ích NSFW chỉ dùng khi tên nó nằm trong đây, link chỉ mở khi người đọc tự đưa.
    let question: String

    private let lock = NSLock()
    private var items: [String: AISourceItem]
    private var autoDownloads = 0
    private var calledPackages: Set<String> = []
    private var chapters: [String: [ChapterResult]] = [:]
    private var links: [String: AIExtensionToolOutput.Link]
    private var toolCalls = 0
    private var toolTexts: [String: String] = [:]
    private var usedTool = false
    private var usedNetworkTool = false

    init(question: String, knownItems: [AISourceItem], knownLinks: [AIExtensionToolOutput.Link] = []) {
        self.question = question.precomposedStringWithCanonicalMapping.lowercased()
        items = Dictionary(knownItems.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
        links = Dictionary(knownLinks.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    func isMentioned(_ ext: Extension) -> Bool {
        let name = ext.name.precomposedStringWithCanonicalMapping.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && question.contains(name)
    }

    func item(_ id: String) -> AISourceItem? {
        locked { items[id] }
    }

    func remember(_ newItems: [AISourceItem]) {
        locked { for item in newItems { items[item.id] = item } }
    }

    /// Lấy một suất tự tải; `false` = đã hết.
    func takeAutoDownload() -> Bool {
        locked {
            guard autoDownloads < Self.maxAutoDownloads else { return false }
            autoDownloads += 1
            return true
        }
    }

    /// Xin gọi một tiện ích; gọi lại tiện ích đã dùng thì không tốn thêm suất.
    func admit(packageId: String) -> Bool {
        locked {
            if calledPackages.contains(packageId) { return true }
            guard calledPackages.count < Self.maxExtensions else { return false }
            calledPackages.insert(packageId)
            return true
        }
    }

    func cachedChapters(of itemId: String) -> [ChapterResult]? {
        locked { chapters[itemId] }
    }

    func cache(_ list: [ChapterResult], of itemId: String) {
        locked { chapters[itemId] = list }
    }

    // MARK: - Công cụ của tiện ích loại `tool`

    func link(_ id: String) -> AIExtensionToolOutput.Link? {
        locked { links[id] }
    }

    func remember(_ newLinks: [AIExtensionToolOutput.Link]) {
        locked { for link in newLinks { links[link.id] = link } }
    }

    /// Link người đọc tự dán vào câu hỏi.
    func isPasted(_ url: String) -> Bool {
        question.contains(url.precomposedStringWithCanonicalMapping.lowercased())
    }

    func takeExtensionToolCall() -> Bool {
        locked {
            guard toolCalls < Self.maxExtensionToolCalls else { return false }
            toolCalls += 1
            return true
        }
    }

    /// Từ lúc này mọi đề xuất của câu trả lời phải chờ duyệt, kể cả ở Bypass.
    func markExtensionToolUsed(network: Bool) {
        locked {
            usedTool = true
            usedNetworkTool = usedNetworkTool || network
        }
    }

    var hasUsedExtensionTool: Bool { locked { usedTool } }
    var hasUsedNetworkTool: Bool { locked { usedNetworkTool } }

    func extensionToolText(_ key: String) -> String? {
        locked { toolTexts[key] }
    }

    func cacheExtensionToolText(_ text: String, key: String) {
        locked { toolTexts[key] = text }
    }

    private func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}
