import SwiftUI

/// Section **tự nạp** của trang Khám phá (hợp đồng vbook "Sections that load on their own"): trang hiện trước với ô giữ
/// chỗ cao cố định, section gọi `script` `execute(input, "")` (`ExploreRenderContext.loadSection`) rồi vẽ bằng chính
/// `ExploreSectionView`. Không có item ⇒ ẩn; lỗi ⇒ dòng "Thử lại". Section **cuối** kiểu xếp dọc mà script trả `data2` ⇒
/// cuộn tới cuối thì nạp tiếp (`LoadMoreFooter`), bỏ item trùng `link`, dừng khi token rỗng / lặp / không thêm gì.
struct ExploreLazySectionView: View {
    let section: ExploreSection
    let context: ExploreRenderContext
    let isLast: Bool
    let onSelectMore: (ExploreAction) -> Void

    private enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    @State private var items: [ExploreItem] = []
    @State private var nextPage: String?
    @State private var phase: Phase = .loading
    @State private var isLoadingMore = false

    /// Ô giữ chỗ lúc đang nạp — cao cố định để trang không nhảy khi section về.
    private static let placeholderHeight: CGFloat = 120

    var body: some View {
        Group {
            switch phase {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: Self.placeholderHeight)
            case .failed(let message):
                VStack(spacing: 8) {
                    Text(section.title.isEmpty ? "Không tải được mục này" : "Không tải được \(context.display(section.title))")
                        .font(.subheadline)
                    Text(message)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                    Button("Thử lại") { Task { await load(reset: true) } }
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity, minHeight: Self.placeholderHeight)
                .padding(.horizontal, 16)
            case .loaded:
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        // Bọc bằng section **gốc** (`filledSection` không mang `script`) + mọi item đã nạp + token trang
                        // kế khi section cuộn tiếp ⇒ feed video ngắn đi tiếp đúng các trang của section.
                        ExploreSectionView(
                            section: filledSection,
                            context: context.scoped(to: section, items: items, token: canScrollOn ? nextPage : nil),
                            onSelectMore: onSelectMore
                        )
                        if canScrollOn {
                            // Nhãn `onAppear:` bắt buộc: closure đuôi không nhãn bị Swift 5 khớp ngược vào `onRetry`
                            // (cảnh báo "backward matching…") ⇒ cuộn tới cuối không bao giờ nạp trang 2.
                            LoadMoreFooter(phase: .loading, token: items.count, onAppear: {
                                Task { await load(reset: false) }
                            })
                        }
                    }
                }
            }
        }
        .task(id: section.id) {
            guard phase == .loading, items.isEmpty else { return }
            await load(reset: true)
        }
    }

    private var filledSection: ExploreSection {
        var copy = ExploreSection(id: section.id, title: section.title, subtitle: section.subtitle, kind: section.kind,
                                  shape: section.shape, items: items, more: section.more)
        copy.input = section.input
        return copy
    }

    private var canScrollOn: Bool {
        isLast && section.kind.isVertical && nextPage != nil
    }

    @MainActor
    private func load(reset: Bool) async {
        guard let loader = context.loadSection else {
            phase = .loaded
            return
        }
        if reset {
            phase = .loading
        } else {
            guard !isLoadingMore, let token = nextPage else { return }
            isLoadingMore = true
            defer { isLoadingMore = false }
            await fetch(loader: loader, page: token, appending: true)
            return
        }
        await fetch(loader: loader, page: "", appending: false)
    }

    @MainActor
    private func fetch(loader: (ExploreSection, String) async throws -> (items: [ExploreItem], next: String?),
                       page: String, appending: Bool) async {
        do {
            let result = try await loader(section, page)
            guard !Task.isCancelled else { return }
            if appending {
                let known = Set(items.map(\.link))
                let fresh = result.items.filter { $0.link.isEmpty || !known.contains($0.link) }
                items += fresh
                nextPage = fresh.isEmpty ? nil : result.next
            } else {
                items = result.items
                nextPage = result.next
            }
            phase = .loaded
        } catch {
            guard !(error is CancellationError), !Task.isCancelled else { return }
            if appending {
                nextPage = nil
            } else {
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
