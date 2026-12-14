import Foundation

/// Lọc ba nhóm của `ShelfBookPartition` (ghim / chưa ghim / lịch sử) theo loại nội dung đang chọn ở **nút lọc** trên
/// header Kệ sách + Lịch sử (`ShelfKindFilterMenuButton`, `@AppStorage("shelfKindFilter")`, giá trị như
/// `ExtensionKindFilterBar`: `""` = tất cả).
///
/// Thuần, chạy mỗi body của `ShelfView` ngay sau partition: loại của sách suy ra **lúc chạy** từ tiện ích nguồn
/// (`ExtensionContentKind.resolve(packageId:)`, `Book` không lưu loại), nên nhớ theo `packageId` để mỗi nguồn chỉ
/// tra một lần — cùng cách `ShelfBookPartition` nhớ kết quả NSFW. Chủ đề / bài báo mở từ item `type: forum|news` của
/// tiện ích khác loại mang loại **theo sách** (`ForumNewsBookKindStore`) — xét trước, như router mở sách.
///
/// Nút lọc chỉ hiện khi kệ ∪ lịch sử có từ 2 loại trở lên — đếm trên **toàn bộ** kệ ∪ lịch sử, **không** tính bộ lọc
/// NSFW (`kindSource`, 1.3.1005 — anh Bửu: "chỉ nsfw của tab kệ sách thiếu chip tất cả/truyện chữ/truyện tranh/phim/âm
/// thanh": trước đây đếm trên danh sách đã lọc NSFW, nên truyện NSFW cùng một loại là mất cả thanh chip ở "Chỉ NSFW").
/// Menu chỉ liệt kê các loại có mặt (`menuKinds`, 1.3.1311 — trước là hàng chip đủ 6 loại). Lựa chọn đã lưu bị **bỏ
/// qua** (coi như "Tất cả") khi nút ẩn hoặc loại đó không còn trên kệ ∪ lịch sử, kẻo kệ rỗng mà menu không có dòng nào
/// được chọn. Chọn một loại không có truyện nào sau lọc NSFW ⇒ màn rỗng "không có truyện loại này".
struct ShelfKindFilter {
    private(set) var pinned: [Book]
    private(set) var unpinned: [Book]
    private(set) var history: [Book]
    /// Các loại có mặt trên kệ ∪ lịch sử (`kindSource`, không lọc NSFW). `.unsupported` gộp vào `.text`, giống
    /// `BookListLayoutScope(kind:)`.
    let presentKinds: Set<ExtensionContentKind>
    /// Loại đang lọc; `nil` = "Tất cả" (kể cả khi nút lọc ẩn).
    let selectedKind: ExtensionContentKind?
    /// Số mục theo loại trên kệ (ghim + chưa ghim) / trong lịch sử, **sau** lọc NSFW, **trước** lọc loại — dòng phụ của
    /// menu lọc.
    private let shelfCounts: [ExtensionContentKind: Int]
    private let historyCounts: [ExtensionContentKind: Int]

    var showsFilterMenu: Bool { presentKinds.count >= 2 }

    /// Dòng của menu lọc (sau "Tất cả"), theo thứ tự loại của kho.
    var menuKinds: [ExtensionContentKind] {
        SearchExtensionScopePolicy.browsableKinds.filter(presentKinds.contains)
    }

    /// Chủ đề diễn đàn / bài báo luôn vẽ kiểu danh sách như Khám phá (`DiscoveryNovelsLayoutView`).
    var forcesList: Bool { selectedKind?.isForumNews == true }

    /// Phạm vi kiểu hiển thị: loại đang lọc, hoặc "Tất cả".
    var scope: BookListLayoutScope {
        selectedKind.map { BookListLayoutScope(kind: $0) } ?? .all
    }

    var isShelfEmpty: Bool { pinned.isEmpty && unpinned.isEmpty }

    /// Số mục của một loại (`nil` = mọi loại) trên kệ hoặc trong lịch sử.
    func count(of kind: ExtensionContentKind?, inHistory: Bool) -> Int {
        let counts = inHistory ? historyCounts : shelfCounts
        guard let kind else { return counts.values.reduce(0, +) }
        return counts[kind] ?? 0
    }

    /// `kindSource` — kệ ∪ lịch sử **chưa** lọc NSFW, chỉ dùng để quyết định nút lọc có hiện không; `nil` ⇒ dùng `parts`.
    init(_ parts: ShelfBookPartition, kindFilter: String, kindSource: ShelfBookPartition? = nil) {
        var kindByPackageId: [String: ExtensionContentKind] = [:]
        var kinds = Set<ExtensionContentKind>()
        let source = kindSource ?? parts
        for group in [source.pinned, source.unpinned, source.history] {
            for book in group {
                kinds.insert(Self.kind(of: book, cache: &kindByPackageId))
            }
        }
        presentKinds = kinds

        // Mọi `packageId` đã nằm trong cache sau vòng trên (`parts` là tập con của `kindSource`) ⇒ không tra kho thêm.
        var shelf: [ExtensionContentKind: Int] = [:]
        for book in parts.pinned + parts.unpinned {
            shelf[Self.kind(of: book, cache: &kindByPackageId), default: 0] += 1
        }
        var past: [ExtensionContentKind: Int] = [:]
        for book in parts.history {
            past[Self.kind(of: book, cache: &kindByPackageId), default: 0] += 1
        }
        shelfCounts = shelf
        historyCounts = past

        let stored = SearchExtensionScopePolicy.selectedKind(kindFilter).map(Self.normalized)
        let selected = kinds.count >= 2 ? stored.flatMap { kinds.contains($0) ? $0 : nil } : nil
        selectedKind = selected

        guard let selected else {
            pinned = parts.pinned
            unpinned = parts.unpinned
            history = parts.history
            return
        }
        pinned = parts.pinned.filter { Self.kind(of: $0, cache: &kindByPackageId) == selected }
        unpinned = parts.unpinned.filter { Self.kind(of: $0, cache: &kindByPackageId) == selected }
        history = parts.history.filter { Self.kind(of: $0, cache: &kindByPackageId) == selected }
    }

    private static func kind(of book: Book, cache: inout [String: ExtensionContentKind]) -> ExtensionContentKind {
        if let forumNews = ForumNewsBookKindStore.shared.kind(bookId: book.bookId) {
            return forumNews
        }
        let packageId = book.extensionPackageId
        if let cached = cache[packageId] {
            return cached
        }
        let resolved = normalized(ExtensionContentKind.resolve(packageId: packageId))
        cache[packageId] = resolved
        return resolved
    }

    private static func normalized(_ kind: ExtensionContentKind) -> ExtensionContentKind {
        kind == .unsupported ? .text : kind
    }
}
