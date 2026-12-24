import SwiftUI

/// Các thẻ và hàng của popup "Chi tiết sách".
extension BookInfoSheet {
    private static let coverWidth: CGFloat = 76
    private static let coverHeight: CGFloat = 110

    // MARK: - Tên, tác giả, bìa

    var identityCard: some View {
        HStack(alignment: .top, spacing: 12) {
            coverButton
            if isEditing { editFields } else { nameRows }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppGlassSheetModifier.rowFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Chỉ đang sửa (✎) mới có nút máy ảnh và bấm được (1.3.1425); lúc xem, bìa là ảnh thường.
    @ViewBuilder
    private var coverButton: some View {
        if isEditing, request.book != nil {
            Button { showingCoverPopup = true } label: {
                cover.overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .frame(width: 26, height: 26)
                        .background(Color.black.opacity(0.7), in: Circle())
                        .padding(4)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Đổi ảnh bìa")
        } else {
            cover
        }
    }

    private var cover: some View {
        BookCoverView(
            bookId: request.bookId,
            coverUrl: request.book?.coverUrl ?? request.coverUrl,
            width: Self.coverWidth,
            height: Self.coverHeight,
            host: request.host,
            extensionPackageId: request.packageId,
            persistsCover: request.book != nil
        )
        .cornerRadius(6)
    }

    private var nameRows: some View {
        let options = displayOptions
        let title = BookDisplayTranslation.title(rawTitle, options)
        let author = DisplayTextFormatter.titleCase(BookDisplayTranslation.author(rawAuthor, options))
        return VStack(alignment: .leading, spacing: 4) {
            copyRow(title, copyLabel: "Sao chép tên") {
                Text(title).font(.headline)
            }
            if isDifferent(rawTitle, title) { originalRow(rawTitle, copyLabel: "Sao chép tên gốc") }
            if !rawAuthor.isEmpty {
                copyRow(author, copyLabel: "Sao chép tác giả") {
                    Text(author).font(.subheadline)
                }
                if isDifferent(rawAuthor, author) { originalRow(rawAuthor, copyLabel: "Sao chép tác giả gốc") }
            }
        }
    }

    /// Chỉ khác viết hoa thì coi như trùng ⇒ không có dòng "Gốc".
    private func isDifferent(_ raw: String, _ shown: String) -> Bool {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .caseInsensitiveCompare(shown.trimmingCharacters(in: .whitespacesAndNewlines)) != .orderedSame
    }

    private func originalRow(_ raw: String, copyLabel: String) -> some View {
        copyRow(raw, copyLabel: copyLabel) {
            Text("Gốc: \(raw)")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func copyRow<Label: View>(
        _ value: String, copyLabel: String, @ViewBuilder label: () -> Label
    ) -> some View {
        HStack(spacing: 6) {
            label()
                .lineLimit(4)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            copyButton(value, label: copyLabel)
        }
        .frame(minHeight: 34)
    }

    private var editFields: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Tên gốc").font(.caption).foregroundStyle(.secondary)
            TextField("Tên gốc", text: $titleInput, axis: .vertical)
                .lineLimit(1...3)
                .modifier(BookInfoFieldStyle())
            Text("Tác giả gốc").font(.caption).foregroundStyle(.secondary)
                .padding(.top, 6)
            TextField("Tác giả gốc", text: $authorInput)
                .modifier(BookInfoFieldStyle())
            Text("Tên và tác giả hiển thị tự dịch lại từ bản gốc.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Chương, link

    var statsCard: some View {
        VStack(alignment: .leading, spacing: 2) {
            if !kind.isForumNews {
                valueRow("Tổng số \(unitNoun)", totalText)
                if supportsDownloads {
                    valueRow("\(unitNoun.capitalized) đã tải", request.book == nil ? "0" : stats.map { "\($0.downloadedCount)" } ?? "…")
                }
            }
            if !sourceLink.isEmpty { linkRow("URL nguồn", sourceLink) }
            if !kind.isForumNews { readingRows }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppGlassSheetModifier.rowFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Mục lục trên máy là số đúng; chưa ghi xuống máy (hoặc truyện chưa lưu) mới lấy số của màn gọi.
    private var totalText: String {
        if let stats, stats.totalCount > 0 { return "\(stats.totalCount)" }
        if stats == nil, request.book != nil { return "…" }
        guard request.knownChapterCount > 0 else { return "—" }
        return request.isChapterCountPartial ? "\(request.knownChapterCount)+" : "\(request.knownChapterCount)"
    }

    @ViewBuilder
    private var readingRows: some View {
        let label = kind == .video ? "Đang xem" : (kind == .audio ? "Đang nghe" : "Đang đọc")
        if let index = readingIndex {
            valueRow(label, "\(stats?.current?.ordinal ?? index + 1) / \(totalText)")
            detailText(readingTitle(index: index))
            if !isImportedFile {
                linkRow("Liên kết \(unitNoun)", stats.map { $0.current?.link ?? "" })
            }
        } else {
            valueRow(label, kind == .video ? "Chưa xem" : (kind == .audio ? "Chưa nghe" : "Chưa đọc"))
        }
    }

    private func readingTitle(index: Int) -> String {
        if let title = stats?.current?.title, !title.isEmpty { return title }
        if stats == nil { return "…" }
        // Tên đã lưu chỉ đúng với chương của tiến độ, không phải chương khác đang mở.
        if let book = request.book, book.currentChapterIndex == index, !book.currentChapterTitle.isEmpty {
            return BookDisplayTranslation.chapterTitle(book.currentChapterTitle, displayOptions)
        }
        return "\(unitNoun.capitalized) \(index + 1)"
    }

    private func valueRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            rowLabel(label)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
        }
        .frame(minHeight: 34)
        .accessibilityElement(children: .combine)
    }

    private func rowLabel(_ label: String) -> some View {
        Text(label)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailText(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .lineLimit(1)
            .truncationMode(.middle)
            .padding(.bottom, 4)
    }

    /// `link == nil` ⇒ đang nạp, rỗng ⇒ nguồn không có link web; hàng vẫn giữ chỗ để sheet không đổi chiều cao.
    @ViewBuilder
    private func linkRow(_ label: String, _ link: String?) -> some View {
        let value = link ?? ""
        HStack(spacing: 8) {
            rowLabel(label)
            Group {
                Button { browserLink = BrowserLink(url: value) } label: {
                    Image(systemName: "globe")
                        .font(.system(size: 17))
                        .frame(width: 36, height: 34)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Mở \(label) trong trình duyệt")
                copyButton(value, label: "Sao chép \(label)")
            }
            .buttonStyle(.borderless)
            .disabled(value.isEmpty)
        }
        .frame(minHeight: 34)
        detailText(link == nil ? "…" : (value.isEmpty ? "Không có link" : value))
    }

    private func copyButton(_ value: String, label: String) -> some View {
        Button { ClipboardCopier.copy(value) } label: {
            AppGlyph.copy.image(size: 17)
                .frame(width: 36, height: 34, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }

    // MARK: - Xoá

    var deleteButton: some View {
        let isEnabled = !isDeleting && !(stats?.deletableIndices.isEmpty ?? true)
        return Button(action: requestDelete) {
            HStack(spacing: 10) {
                if isDeleting {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "trash")
                }
                Text("Xoá \(unitNoun) đã tải")
                Spacer(minLength: 0)
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.red)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}
