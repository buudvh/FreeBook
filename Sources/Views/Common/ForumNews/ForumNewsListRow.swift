import SwiftUI

/// Hàng danh sách của nguồn diễn đàn / tin tức (mockup F1 / F2, plan `2026-12-10-plan-forum-news-extension.md`): dùng ở
/// khung danh sách Khám phá (`DiscoveryNovelsLayoutView` — tab, Thể loại, Xem thêm) và các section `board_list` /
/// `thread_list` / `news_list`.
/// - **Ván** (board): icon + tên + mô tả + "N chủ đề · M bài" + ›.
/// - **Chủ đề**: avatar · tên (nhãn `<tag>` thành chip, 📌 ghim / 🔒 khoá ở đầu) · "tác giả · giờ · ván" · "Mới nhất: …" ·
///   cột phải số trả lời (đỏ khi `hot`) + lượt xem.
/// - **Bài báo**: tên 2 dòng · "tác giả · giờ" · `tag` · ảnh **bên phải** (không ảnh ⇒ chỉ chữ).
/// Đã mở (`ForumNewsReadMarks`) ⇒ chữ mờ + "đã đọc". Chữ Trung đi `textStore` của màn (QT / bộ dịch tiện ích).
struct ForumNewsListRow: View {
    enum Kind: Equatable {
        case board
        case thread
        case news
    }

    let item: ExtensionItemResult
    let kind: Kind
    let packageId: String
    let sourceHost: String?
    let textStore: ExtensionTextTranslationStore

    /// Kiểu hàng của một item: nguồn diễn đàn ⇒ ván (có `threads` / `posts`) hoặc chủ đề; nguồn tin tức ⇒ bài báo; nguồn
    /// khác ⇒ theo `type` của item (`forum` / `news`), không thì `nil` (hàng truyện thường).
    static func kind(for item: ExtensionItemResult, sourceKind: ExtensionContentKind?) -> Kind? {
        let effective: ExtensionContentKind?
        if let sourceKind, sourceKind.isForumNews {
            effective = sourceKind
        } else {
            effective = ExtensionContentKind.itemKind(item.type)
        }
        switch effective {
        case .forum: return item.forumInfo?.isBoard == true ? .board : .thread
        case .news: return .news
        default: return nil
        }
    }

    private var info: ForumListInfo { item.forumInfo ?? ForumListInfo() }
    /// Đọc mốc của kho trước khi tra ⇒ hàng vẽ lại khi vừa mở mục từ danh sách rồi quay về (kho không tự phát thay đổi).
    private var isRead: Bool {
        _ = ForumNewsReadMarks.Revision.shared.value
        return kind != .board && ForumNewsReadMarks.shared.isRead(packageId: packageId, link: item.link)
    }
    private var referer: String? { ExtensionHostResolver.nonEmpty(item.host) ?? sourceHost }

    var body: some View {
        Group {
            switch kind {
            case .board: boardRow
            case .thread: threadRow
            case .news: newsRow
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    // MARK: - Ván

    private var boardRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 18))
                .foregroundColor(.accentColor)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(textStore.text(item.name, kind: .meta))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.primary)
                    .lineLimit(2)
                let counts = [info.threadCount.isEmpty ? nil : "\(info.threadCount) chủ đề",
                              info.postCount.isEmpty ? nil : "\(info.postCount) bài"].compactMap { $0 }
                let detail = [textStore.text(item.description.cleanHTML(), kind: .meta), counts.joined(separator: " · ")]
                    .filter { !$0.isEmpty }.joined(separator: " · ")
                if !detail.isEmpty {
                    Text(detail)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Chủ đề

    private var threadRow: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(Color(.secondarySystemBackground))
                .frame(width: 30, height: 30)
                .overlay { RemoteCoverImage(url: item.avatar, referer: referer, placeholderSymbol: "person.fill") }
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 3) {
                threadTitle
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(isRead ? .secondary : .primary)
                    .lineLimit(2)
                Text(threadMeta)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                if !info.lastPostUser.isEmpty || !info.lastPostTime.isEmpty {
                    Text("Mới nhất: " + [info.lastPostUser, ForumNewsTimeFormatter.display(info.lastPostTime)]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if !info.replies.isEmpty || !info.views.isEmpty {
                VStack(alignment: .trailing, spacing: 2) {
                    if !info.replies.isEmpty {
                        Text(info.replies)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(info.isHot ? .red : .secondary)
                    }
                    if !info.views.isEmpty {
                        Text("\(info.views) xem")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                .lineLimit(1)
            }
        }
    }

    /// Ghim / khoá đầu dòng, nhãn `<tag>` thành chữ đậm có nền màu (`Text` ghép — một dòng chảy như chữ thường).
    private var threadTitle: Text {
        var result = Text("")
        if info.isPinned { result = result + Text(Image(systemName: "pin.fill")).foregroundColor(.orange) + Text(" ") }
        if info.isLocked { result = result + Text(Image(systemName: "lock.fill")).foregroundColor(.secondary) + Text(" ") }
        for segment in ThreadTitleTagParser.segments(item.name) {
            switch segment.kind {
            case .text:
                result = result + Text(textStore.text(segment.text, kind: .meta))
            case .tag(let background, _):
                let tint = background.flatMap(Self.color(hex:)) ?? .accentColor
                result = result + Text(" \(textStore.text(segment.text, kind: .meta)) ")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(tint) + Text(" ")
            }
        }
        return result
    }

    private var threadMeta: String {
        var parts = [ChineseTextPipeline.author(item.author, textStore.options), ForumNewsTimeFormatter.display(info.time)]
        if !info.board.isEmpty { parts.append(textStore.text(info.board, kind: .meta)) }
        if isRead { parts.insert("đã đọc", at: 0) }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: - Bài báo

    private var newsRow: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(textStore.text(item.name, kind: .meta))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(isRead ? .secondary : .primary)
                    .lineLimit(3)
                let meta = [isRead ? "đã đọc" : "", ChineseTextPipeline.author(item.author, textStore.options),
                            ForumNewsTimeFormatter.display(info.time)].filter { !$0.isEmpty }
                if !meta.isEmpty {
                    Text(meta.joined(separator: " · "))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                if !item.tag.isEmpty {
                    Text(textStore.text(item.tag, kind: .meta))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if !item.cover.isEmpty {
                RemoteCoverImage(url: item.cover, referer: referer)
                    .frame(width: 84, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    /// `#RRGGBB` / `#AARRGGBB` ⇒ màu; sai dạng ⇒ `nil`.
    static func color(hex raw: String) -> Color? {
        let hex = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard hex.count == 6 || hex.count == 8, let value = UInt64(hex, radix: 16) else { return nil }
        let alpha = hex.count == 8 ? Double((value >> 24) & 0xFF) / 255 : 1
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        return Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
