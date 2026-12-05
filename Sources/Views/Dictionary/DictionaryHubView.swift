import SwiftUI

struct DictionaryHubView: View {
    let bookId: String
    var bookName: String = ""
    /// Gốc màn trình bày riêng (Reader, truyện tranh, phim — **toàn màn hình** từ 1.3.1188, anh Bửu: "màn từ điển và các màn
    /// con truy cập từ nav của nó hiển thị full", "thêm nút mũi tên xuống bên trái giống lọc name local") ⇒ tiêu đề trái kèm
    /// nút ⌄ để đóng (không vuốt xuống đóng được); đẩy từ Chi tiết truyện ⇒ tiêu đề giữa cạnh nút back.
    var isPresentedAsSheet = false

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var translationManager = TranslationManager.shared
    @ObservedObject private var mergeTask = DictionaryMergeTask.shared
    @State private var refreshToken = UUID()
    /// Bảng hỏi trước khi Gộp (1.3.1216, kiểu B ở mockup anh Bửu chọn — bảng chọn từ đáy màn).
    @State private var confirmingMerge = false

    var body: some View {
        List { Group {
            // Names đứng trên VietPhrase ở cả hai section.
            Section(header: Text("Từ Điển Riêng (Truyện)")) {
                NavigationLink(destination: DictionaryListView(type: .names, bookId: bookId, bookName: bookName)) {
                    DictionaryNavRow(
                        title: "Names Riêng",
                        icon: "person.text.rectangle",
                        iconColor: .orange,
                        subtitle: bookEntryCount(type: .names)
                    )
                }
                NavigationLink(destination: DictionaryListView(type: .vietPhrase, bookId: bookId, bookName: bookName)) {
                    DictionaryNavRow(
                        title: "VietPhrase Riêng",
                        icon: "doc.text",
                        iconColor: .blue,
                        subtitle: bookEntryCount(type: .vietPhrase)
                    )
                }
            }

            Section {
                NavigationLink(destination: DictionaryListView(type: .names, bookId: nil, contextBookId: bookId)) {
                    DictionaryNavRow(
                        title: "Names Chung",
                        icon: "person.2",
                        iconColor: .purple,
                        subtitle: globalStatusText(type: .names)
                    )
                }
                NavigationLink(destination: DictionaryListView(type: .vietPhrase, bookId: nil, contextBookId: bookId)) {
                    DictionaryNavRow(
                        title: "VietPhrase Chung",
                        icon: "book.closed",
                        iconColor: .green,
                        subtitle: globalStatusText(type: .vietPhrase)
                    )
                }

                // Gộp = sinh file text mới rồi **tự nhập** vào VietPhrase gốc (1.3.1216, có sao lưu + khôi phục khi lỗi —
                // `DictionaryMergeImporter`). Ghi thẳng từ điển gốc + xoá danh sách từ chỉnh sửa ⇒ hỏi trước. Nhập lỗi ⇒
                // file gộp giữ lại ở màn Thông báo (thử lại / xuất / bỏ).
                Button {
                    confirmingMerge = true
                } label: {
                    DictionaryNavRow(
                        title: "Gộp vào Từ Điển Chung",
                        icon: "arrow.triangle.merge",
                        iconColor: .teal,
                        subtitle: mergeTask.statusText
                    )
                }
                .disabled(mergeTask.isRunning || mergeTask.hasResult)

                if let progress = mergeTask.runningProgress {
                    ProgressView(value: progress) {
                        Text(mergeTask.runningNote ?? "Đang gộp VietPhrase…").font(.caption)
                    }
                }
            } header: {
                Text("Từ Điển Chung (Toàn Cục)")
            }

            Section(header: Text("Rule Dịch")) {
                NavigationLink(destination: QuickTranslationRuleListView(scope: .book(bookId))) {
                    DictionaryNavRow(
                        title: "Rule Riêng (Truyện)",
                        icon: "function",
                        iconColor: .teal,
                        subtitle: ruleStatusText(scope: .book(bookId))
                    )
                }
                // Bộ tên chương (1.3.683): dùng chung mọi truyện, chỉ áp khi dịch tên chương — đứng giữa vì thứ tự
                // ưu tiên là riêng > tên chương > chung.
                NavigationLink(destination: QuickTranslationRuleListView(scope: .chapterTitle, contextBookId: bookId)) {
                    DictionaryNavRow(
                        title: "Rule Tên chương",
                        icon: "list.bullet.rectangle",
                        iconColor: .cyan,
                        subtitle: ruleStatusText(scope: .chapterTitle)
                    )
                }
                NavigationLink(destination: QuickTranslationRuleListView(scope: .global, contextBookId: bookId)) {
                    DictionaryNavRow(
                        title: "Rule Chung (Toàn cục)",
                        icon: "function",
                        iconColor: .indigo,
                        subtitle: ruleStatusText(scope: .global)
                    )
                }
            }

            Section {
                NavigationLink(
                    destination: TTSReplacementManagerView(bookId: bookId, bookName: bookName)
                ) {
                    DictionaryNavRow(
                        title: "Thay thế từ TTS riêng",
                        icon: "textformat.alt",
                        iconColor: .brown,
                        subtitle: ttsReplacementStatusText
                    )
                }
            } header: {
                Text("Thay thế từ (TTS)")
            }
        }.glassSheetRows() }
        .id(refreshToken)
        .pageTitle("Từ Điển", style: isPresentedAsSheet ? .leading : .centered, leadingIcon: isPresentedAsSheet
            ? HeaderLeadingIconButton(systemName: "chevron.down", accessibilityLabel: "Đóng Từ điển") { dismiss() }
            : nil)
        // Lệnh về chương TTS đang đọc (sheet nghe, widget, hub…) ⇒ đóng màn Từ điển toàn màn, kèm mọi danh sách đẩy vào
        // trên nó — như màn AI toàn màn (`ReaderAIFullScreenView`). Reader còn tự đóng + hoãn cú nhảy
        // (`ReaderView.handlePlayingChapterJumpRequest`); đường Reader bị coi là đã đóng thì Kệ mở lại Reader.
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("openCurrentlyPlayingReader"))) { _ in
            closeForPlayingChapter()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("navigateReaderToPlayingChapter"))) { _ in
            closeForPlayingChapter()
        }
        .onAppear {
            translationManager.clearBookDictCache(for: bookId)
            mergeTask.refreshFromDisk()
            refreshToken = UUID()
        }
        .confirmationDialog("Gộp vào Từ Điển Chung", isPresented: $confirmingMerge, titleVisibility: .hidden) {
            Button("Gộp và nhập vào VietPhrase") { mergeTask.startMerge() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text(mergeConfirmMessage)
        }
        .onChange(of: mergeTask.phase) { _, phase in
            switch phase {
            case .imported(let count):
                ToastManager.shared.show(message: "Đã gộp và nhập \(Self.formatted(count)) từ vào VietPhrase", type: .success)
            case .failed(let message):
                ToastManager.shared.show(message: message, type: .error)
            default:
                break
            }
        }
    }

    /// Chỉ khi trình bày riêng (toàn màn từ Reader / truyện tranh / phim); đẩy từ Chi tiết thì Reader tự gỡ Chi tiết.
    private func closeForPlayingChapter() {
        guard isPresentedAsSheet else { return }
        AppLogger.shared.log("📖 [Dictionary] Về chương đang đọc ⇒ đóng màn Từ điển")
        dismiss()
    }

    /// Lời của bảng hỏi Gộp: số từ chỉnh sửa / đã xoá của VietPhrase Chung (cùng số ở hàng "VietPhrase Chung").
    private var mergeConfirmMessage: String {
        let custom = Self.formatted(translationManager.customVietPhraseDict?.wordCount ?? 0)
        let deleted = Self.formatted(translationManager.deletedVietPhrase.count)
        return "Gộp \(custom) từ chỉnh sửa và \(deleted) từ đã xoá vào VietPhrase chung. "
            + "Danh sách từ chỉnh sửa về 0. Lỗi thì tự khôi phục."
    }

    /// "1.234" — dấu chấm hàng nghìn.
    private static func formatted(_ count: Int) -> String {
        count.formatted(.number.locale(Locale(identifier: "vi_VN")))
    }

    /// "N đang bật • M đã tắt" cho một phạm vi rule. Bộ rule không đi kèm app nên rỗng là bình thường.
    private func ruleStatusText(scope: QuickTranslationRuleScope) -> String {
        let snapshot: QuickTranslationRuleSnapshot?
        switch scope {
        case .global:
            snapshot = QuickTranslationRuleStore.shared.currentSnapshot
        case .chapterTitle:
            snapshot = QuickTranslationRuleChapterStore.shared.currentSnapshot
        case .book(let identifier):
            snapshot = QuickTranslationRuleBookStore.shared.snapshot(for: identifier)
        }
        guard let snapshot, !snapshot.rules.isEmpty else {
            switch scope {
            case .global: return "Chưa có bộ rule chung"
            case .chapterTitle: return "Chưa có rule tên chương"
            case .book: return "Chưa có rule riêng"
            }
        }

        let disabled = Set(QuickTranslationRuleDisableStore.shared.disabledPatterns(for: scope))
        let disabledCount = snapshot.rules.filter { disabled.contains($0.pattern) }.count
        return "\(snapshot.ruleCount - disabledCount) đang bật • \(disabledCount) đã tắt"
    }

    /// "N rule riêng" cho truyện này — đọc **tầng riêng** của truyện, không tính rule chung.
    ///
    /// Đọc file ngay trong `body` giống `bookEntryCount` ở trên; manager có cache nên chỉ lần đầu là chạm đĩa.
    private var ttsReplacementStatusText: String {
        let count = TTSReplacementManager.shared.rules(bookId: bookId).count
        return count == 0 ? "Chưa có rule riêng" : "\(count) rule riêng"
    }

    private func bookEntryCount(type: DictType) -> String {
        let bookDir = translationManager.translateDirectory
            .appendingPathComponent("books").appendingPathComponent(bookId)
        let txtUrl = bookDir.appendingPathComponent("\(type.fileName).txt")

        let count = DictionaryTextFileStore.loadCount(from: txtUrl)
        if count == 0 {
            return "Chưa có dữ liệu"
        }
        return "\(count) từ"
    }

    private func globalStatusText(type: DictType) -> String {
        switch type {
        case .vietPhrase:
            let count = translationManager.customVietPhraseDict?.wordCount ?? 0
            let deletedCount = translationManager.deletedVietPhrase.count
            return "\(count) từ chỉnh sửa • \(deletedCount) từ đã xóa"
        case .names:
            let count = translationManager.customNamesDict?.wordCount ?? 0
            let deletedCount = translationManager.deletedNames.count
            return "\(count) từ chỉnh sửa • \(deletedCount) từ đã xóa"
        }
    }
}

// MARK: - Row Subview

private struct DictionaryNavRow: View {
    let title: String
    let icon: String
    let iconColor: Color
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(iconColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.body)
                    .fontWeight(.medium)
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
