import SwiftUI

/// Kết quả của công cụ tiện ích dưới một câu trả lời: ảnh, bảng, truyện mở được, nguồn từ web, thẻ xác minh (mockup
/// https://claude.ai/artifact/JhnUXQHsi9sEDPBREPKe3D khung 3, 9). App vẽ hết, tiện ích chỉ đưa dữ liệu.
struct ReaderAIToolOutputView: View {
    let steps: [AIToolStep]
    /// Câu trả lời, để biết nguồn nào thật sự được dẫn.
    let content: String
    /// `nil` = không phải tin cuối, không tìm lại được.
    let onRetry: (() -> Void)?
    let onOpenLink: (AIExtensionToolOutput.Link) -> Void
    let onOpenItem: (AISourceItem) -> Void

    @State private var gallery: RichImageGallery?

    private static let maxUncitedLinks = 3

    static func applies(to steps: [AIToolStep]?) -> Bool {
        steps?.contains { $0.toolOutput != nil } == true
    }

    private var outputs: [AIExtensionToolOutput] { steps.compactMap(\.toolOutput) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            pictureRow
            ForEach(Array(outputs.compactMap(\.table).enumerated()), id: \.offset) { _, table in
                ReaderAIToolTableView(table: table)
            }
            bookList
            linkList
            ForEach(Array(verifications.enumerated()), id: \.offset) { _, verification in
                ReaderAIToolVerificationCard(verification: verification, onRetry: onRetry)
            }
        }
        .fullScreenCover(item: $gallery) { gallery in
            RichImageViewer(gallery: gallery) { self.gallery = nil }
        }
    }

    // MARK: - Ảnh

    @ViewBuilder
    private var pictureRow: some View {
        let pictures = outputs.flatMap(\.pictures)
        if !pictures.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(Array(pictures.enumerated()), id: \.offset) { index, picture in
                        Button {
                            gallery = RichImageGallery(entries: pictures.map {
                                .init(url: $0.url, headers: $0.page.isEmpty ? [:] : ["Referer": $0.page])
                            }, startIndex: index)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                RemoteCoverImage(url: picture.url, referer: picture.page.isEmpty ? nil : picture.page)
                                    .frame(width: 140, height: 105)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                Text(picture.title)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                    .frame(width: 140, alignment: .leading)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Phóng to ảnh \(picture.title)")
                    }
                }
            }
        }
    }

    // MARK: - Truyện và nguồn web

    /// Truyện AI đã dẫn link trong câu trả lời thì không liệt kê lại.
    @ViewBuilder
    private var bookList: some View {
        let books = unique(steps.filter { $0.toolOutput != nil }.flatMap { $0.items ?? [] })
            .filter { !content.contains("\(AISourceItem.scheme):\($0.id)") }
        if !books.isEmpty {
            card(title: "Mở được bằng tiện ích đã cài") {
                ForEach(books.prefix(5)) { book in
                    row(title: book.name, detail: book.sourceName, icon: "book.closed") { onOpenItem(book) }
                }
            }
        }
    }

    @ViewBuilder
    private var linkList: some View {
        let links = shownLinks
        if !links.isEmpty {
            card(title: "Nguồn từ web") {
                ForEach(links) { link in
                    row(title: link.title, detail: link.host, icon: "globe") { onOpenLink(link) }
                }
            }
        }
    }

    /// Nguồn được dẫn trong câu trả lời; không dẫn nguồn nào thì vài kết quả của lần tìm cuối.
    private var shownLinks: [AIExtensionToolOutput.Link] {
        let all = unique(outputs.flatMap(\.links))
        let cited = all.filter { content.contains("\(AIExtensionToolOutput.Link.scheme):\($0.id)") }
        guard cited.isEmpty else { return cited }
        return Array((outputs.last { !$0.links.isEmpty }?.links ?? []).prefix(Self.maxUncitedLinks))
    }

    /// Mỗi trang chỉ một thẻ dù AI thử nhiều lần.
    private var verifications: [AIExtensionToolOutput.Verification] {
        var seen = Set<String>()
        return outputs.compactMap(\.verification).filter { seen.insert($0.title).inserted }
    }

    private func unique<T: Identifiable>(_ list: [T]) -> [T] {
        var seen = Set<T.ID>()
        return list.filter { seen.insert($0.id).inserted }
    }

    private func card<Content: View>(title: String, @ViewBuilder rows: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
            rows()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func row(title: String, detail: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundColor(.secondary)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(detail)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
