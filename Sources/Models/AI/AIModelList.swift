import Foundation

/// Danh sách model của một provider cùng model đang chọn. Mọi thao tác giữ hai luật: không trùng tên, và model đang chọn
/// luôn nằm trong danh sách (xoá đúng model đang chọn ⇒ chọn model đầu danh sách).
public struct AIModelList: Equatable, Sendable {
    public private(set) var models: [String]
    public private(set) var selected: String
    /// Kết quả lần "Load từ API" gần nhất — đánh dấu model không còn thấy ở API. Rỗng = chưa Load lần nào.
    public private(set) var lastLoaded: [String]

    public init(models: [String] = [], selected: String = "", lastLoaded: [String] = []) {
        self.models = models
        self.selected = selected
        self.lastLoaded = lastLoaded
        repairSelection()
    }

    public mutating func select(_ model: String) {
        guard models.contains(model) else { return }
        selected = model
    }

    /// Thêm vào **cuối** danh sách, giữ nguyên thứ tự đang có.
    public mutating func append(_ names: [String]) {
        for name in names.map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) }) where !name.isEmpty && !models.contains(name) {
            models.append(name)
        }
        repairSelection()
    }

    public mutating func remove(_ names: Set<String>) {
        models.removeAll { names.contains($0) }
        repairSelection()
    }

    /// Dời các mục ở `source` tới trước vị trí `destination` (cùng nghĩa với `onMove` của SwiftUI).
    public mutating func move(from source: IndexSet, to destination: Int) {
        let moving = source.map { models[$0] }
        let target = destination - source.count(in: 0..<destination)
        for index in source.reversed() { models.remove(at: index) }
        models.insert(contentsOf: moving, at: target)
    }

    public mutating func recordLoaded(_ names: [String]) {
        lastLoaded = names
    }

    public func isMissingFromLastLoad(_ model: String) -> Bool {
        !lastLoaded.isEmpty && !lastLoaded.contains(model)
    }

    private mutating func repairSelection() {
        if !models.contains(selected) { selected = models.first ?? "" }
    }
}
