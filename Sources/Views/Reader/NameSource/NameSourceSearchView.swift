import SwiftUI

/// Bước tìm / dán link của màn "Name từ tiện ích" — mockup N2 (plan `2026-12-10-plan-name-extension.md`). Mọi khối luôn có
/// mặt, cao cố định (luật thiết kế màn của anh Bửu): hàng chip tiện ích, dòng "Lần trước", ô tìm, ô link + "Lấy name",
/// danh sách kết quả (đang tải / rỗng / lỗi thay chữ tại chỗ).
struct NameSourceSearchView: View {
    @Bindable var session: NameSourceSession
    /// Mở trình duyệt "Mở link lỗi" (màn gốc giữ `errorLinkBrowser`).
    let onOpenErrorLink: (SourceErrorLink) -> Void

    @FocusState private var focusedField: Field?

    private enum Field {
        case query
        case link
    }

    private static let rowHeight: CGFloat = 36
    private static let stampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.dateFormat = "dd/MM HH:mm"
        return formatter
    }()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 10) {
                if session.extensions.isEmpty {
                    emptyExtensions
                } else {
                    extensionChips
                    lastRunRow
                    queryField
                    linkField
                    fetchStatusLine
                    results
                }
            }
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Khối

    private var emptyExtensions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Chưa cài tiện ích lấy name", systemImage: "puzzlepiece.extension")
                .font(.headline)
            Text("Cài tiện ích loại name (vd Sangtacviet Name, Wikidich Name) ở tab Tiện ích rồi mở lại màn này.")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 24)
    }

    private var extensionChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(session.extensions) { ext in
                    let selected = ext.packageId == session.selectedPackageId
                    Button {
                        session.select(packageId: ext.packageId)
                    } label: {
                        HStack(spacing: 6) {
                            ExtensionIconView(localPath: ext.localPath, iconUrl: ext.iconUrl, size: 18, packageId: ext.packageId)
                            Text(ext.name)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .foregroundColor(selected ? .accentColor : .primary)
                        .background(selected ? Color.accentColor.opacity(0.18) : Color.clear, in: Capsule())
                        .overlay(Capsule().stroke(selected ? Color.accentColor.opacity(0.6) : Color.secondary.opacity(0.35)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// "🕘 Lần trước · dd/MM HH:mm · N bộ ›" — chưa có thì dòng mờ giữ chỗ.
    private var lastRunRow: some View {
        Button {
            session.openSavedRun()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundColor(.secondary)
                if let run = session.run, let date = session.savedRunDate {
                    Text("Lần trước · \(Self.stampFormatter.string(from: date))")
                        .foregroundColor(.primary)
                    Spacer(minLength: 8)
                    Text("\(run.packs.count) bộ")
                        .foregroundColor(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                } else {
                    Text("Chưa lấy lần nào")
                        .foregroundColor(.secondary)
                    Spacer(minLength: 0)
                }
            }
            .font(.subheadline)
            .padding(.horizontal, 12)
            .frame(height: Self.rowHeight + 4)
            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(session.run == nil)
    }

    private var queryField: some View {
        let canSearch = session.selectedHasSearch
        return HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("", text: $session.query, prompt: Text(canSearch ? "Tên truyện" : "Tiện ích này không có tìm kiếm"))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focusedField, equals: .query)
                .onSubmit { session.search() }
            // Nút "Tìm" cạnh ô (cùng khuôn "Lấy name" của ô link); đang tìm trang đầu thì vòng xoay giữ đúng chỗ.
            if session.searchState == .loading && session.searchResults.isEmpty {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 72)
            } else {
                Button("Tìm") {
                    focusedField = nil
                    session.search()
                }
                .font(.subheadline.weight(.semibold))
                .frame(width: 72)
                .disabled(session.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .font(.subheadline)
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .frame(height: Self.rowHeight)
        .background(Color(UIColor.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
        .disabled(!canSearch)
        .opacity(canSearch ? 1 : 0.45)
    }

    private var linkField: some View {
        HStack(spacing: 6) {
            Image(systemName: "link")
                .foregroundColor(.secondary)
            TextField("", text: $session.link, prompt: Text("Dán link truyện…"))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .focused($focusedField, equals: .link)
                .onSubmit { session.fetchNames(url: session.link) }
            if session.fetchState == .loading {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 72)
            } else {
                Button("Lấy name") {
                    focusedField = nil
                    session.fetchNames(url: session.link)
                }
                .font(.subheadline.weight(.semibold))
                .frame(width: 72)
                .disabled(session.link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .font(.subheadline)
        .padding(.leading, 10)
        .padding(.trailing, 4)
        .frame(height: Self.rowHeight)
        .background(Color(UIColor.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Dòng trạng thái giữ chỗ của lượt lấy name: đang lấy / lỗi (+ Mở link lỗi) / gợi ý.
    private var fetchStatusLine: some View {
        HStack(spacing: 8) {
            switch session.fetchState {
            case .loading:
                Text("Đang lấy name…")
                    .foregroundColor(.secondary)
            case .failed(let message):
                Text(message)
                    .foregroundColor(.red)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if let link = session.fetchErrorLink {
                    Button("Mở link lỗi") { onOpenErrorLink(link) }
                        .font(.caption.weight(.semibold))
                }
            case .idle:
                Text(session.selectedHasSearch ? "Tìm theo tên hoặc dán link truyện" : "Dán link truyện của nguồn")
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .frame(height: 20)
    }

    // MARK: - Kết quả tìm

    @ViewBuilder
    private var results: some View {
        switch session.searchState {
        case .failed(let message):
            VStack(alignment: .leading, spacing: 6) {
                Text("Không tìm được: \(message)")
                    .font(.subheadline)
                    .foregroundColor(.red)
                ErrorLinkCaption(link: session.searchErrorLink)
                if let link = session.searchErrorLink {
                    Button("Mở link lỗi") { onOpenErrorLink(link) }
                        .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.vertical, 8)
        case .loading where session.searchResults.isEmpty:
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        default:
            if session.searchResults.isEmpty {
                if session.hasSearched {
                    Text("Không tìm thấy truyện")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                }
            } else {
                ForEach(session.searchResults) { item in
                    resultRow(item)
                }
                if session.searchNextPage != nil {
                    // Nhãn `onAppear:` bắt buộc: closure đuôi không nhãn bị Swift 5 khớp ngược vào `onRetry` ⇒ không tải tiếp.
                    LoadMoreFooter(phase: .loading, token: session.searchResults.count, onAppear: {
                        session.loadMoreSearch()
                    })
                }
            }
        }
    }

    private func resultRow(_ item: ExtensionItemResult) -> some View {
        Button {
            focusedField = nil
            session.link = item.link
            session.fetchNames(url: item.link)
        } label: {
            HStack(spacing: 10) {
                RemoteCoverImage(url: item.cover, referer: item.host.isEmpty ? session.selectedExtension?.sourceUrl : item.host,
                                 placeholderSymbol: "book.closed")
                    .frame(width: 40, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    Text([item.author, item.host].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(Color(UIColor.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(session.fetchState == .loading)
    }
}
