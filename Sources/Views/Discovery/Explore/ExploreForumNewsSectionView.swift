import SwiftUI

/// Bốn kiểu section diễn đàn / tin tức của trang Khám phá (hợp đồng vbook, mockup F1 / F2): `news_hero` (bài đầu thẻ ảnh
/// lớn có tên + "tác giả · giờ" đè lên, còn lại hàng bài báo), `news_list`, `board_list`, `thread_list` — hàng là
/// `ForumNewsListRow`. Chạm hàng ⇒ `context.onSelect` (action `list` của ván mở danh sách chủ đề, chủ đề / bài báo mở
/// thẳng màn đọc qua router).
struct ExploreForumNewsSectionView: View {
    let kind: ExploreSection.Kind
    let items: [ExploreItem]
    let context: ExploreRenderContext

    var body: some View {
        LazyVStack(alignment: .leading, spacing: BookListPanelModifier.stackSpacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if kind == .newsHero && index == 0 && !item.cover.isEmpty {
                    hero(item)
                } else {
                    row(item)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private var rowKind: ForumNewsListRow.Kind {
        switch kind {
        case .boardList: return .board
        case .threadList: return .thread
        default: return .news
        }
    }

    private func row(_ item: ExploreItem) -> some View {
        Button {
            context.onSelect(item)
        } label: {
            ForumNewsListRow(
                item: ExploreRenderContext.listItem(item, detailUrl: item.link),
                kind: rowKind == .thread && item.forumInfo?.isBoard == true ? .board : rowKind,
                packageId: context.packageId,
                sourceHost: context.sourceHost,
                textStore: context.textStore
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }

    private func hero(_ item: ExploreItem) -> some View {
        Button {
            context.onSelect(item)
        } label: {
            Color(UIColor.secondarySystemBackground)
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .overlay { RemoteCoverImage(url: item.cover, referer: context.referer(for: item)) }
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(context.display(item.name))
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(2)
                        let meta = [item.author, ForumNewsTimeFormatter.display(item.forumInfo?.time ?? "")]
                            .filter { !$0.isEmpty }
                        if !meta.isEmpty {
                            Text(meta.joined(separator: " · "))
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.85))
                                .lineLimit(1)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.45))
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}
