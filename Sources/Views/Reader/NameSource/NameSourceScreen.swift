import SwiftUI

/// Màn **"Name từ tiện ích"** (Reader › "…" › hàng ngay dưới "Lọc name local", plan `2026-12-10-plan-name-extension.md`,
/// mockup N2–N5 anh Bửu duyệt 2026-12-10): lấy bộ name từ trang truyện bằng tiện ích loại `name` (Sangtacviet, Wikidich…)
/// rồi duyệt **từng bộ** và lưu vào Name / VP riêng của truyện.
///
/// Toàn màn (`fullScreenCover`, khuôn `LocalNameFilterSheet`): ⌄ trước tiêu đề để đóng, nền trang thường phủ vùng an toàn.
/// Ba bước (`NameSourceSession`): tìm / dán link (N2) ⇒ danh sách bộ (N3, nút ‹ về N2, ↻ lấy lại) ⇒ màn duyệt name sẵn có
/// thay cả gốc (N4, `ReaderAINameReviewSheet` + `.nameSource`), nút ‹ về N3. Sheet "Luật lọc" (N5) và trình duyệt "Mở link
/// lỗi" gắn ở **gốc** màn này — sheet phủ lên, màn dưới đứng yên. Đóng màn / vào nền ⇒ ghi lại chỉnh tay của bộ đang duyệt.
struct NameSourceScreen: View {
    let bookId: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: NameSourceSession
    @State private var showingRules = false
    /// Link đang mở trong trình duyệt "Mở link lỗi" (đóng lại ⇒ chép cookie + thử lại việc vừa lỗi).
    @State private var errorLink: SourceErrorLink?

    init(bookId: String, bookTitle: String, bookDetailUrl: String) {
        self.bookId = bookId
        _session = State(initialValue: NameSourceSession(bookId: bookId, bookTitle: bookTitle, bookDetailUrl: bookDetailUrl))
    }

    var body: some View {
        ZStack {
            if let pack = session.reviewingPack {
                reviewSheet(for: pack)
                    .id(pack.id)
            } else {
                NavigationStack {
                    stageContent
                }
            }
        }
        // Nền đặc phủ vùng an toàn như `LocalNameFilterSheet` (sheet chồng sheet trên màn toàn màn từng lộ header Reader).
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .glassPremeasuredSheet(isPresented: $showingRules, key: "Luật lọc · name tiện ích", onDismiss: {
            session.reapplyRules()
        }) {
            NameSourceFilterRulesSheet()
        }
        .errorLinkBrowser(link: $errorLink, packageId: session.selectedPackageId) {
            session.retryFailed()
        }
        .onAppear { session.prepare(installed: ExtensionLibraryRepository.shared.installed) }
        .onDisappear { session.persist() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background { session.persist() }
        }
        // Lệnh về chương TTS đang đọc ⇒ đóng màn như ⌄ (Reader tự hoãn cú nhảy).
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("openCurrentlyPlayingReader"))) { _ in
            close()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("navigateReaderToPlayingChapter"))) { _ in
            close()
        }
    }

    @ViewBuilder
    private var stageContent: some View {
        switch session.stage {
        case .search:
            NameSourceSearchView(session: session) { errorLink = $0 }
                .pageTitle("Name từ tiện ích", leadingIcon: HeaderLeadingIconButton(
                    systemName: "chevron.down", accessibilityLabel: "Đóng Name từ tiện ích"
                ) { close() })
        case .packs:
            NameSourcePackListView(session: session) { errorLink = $0 }
                .pageTitle("Bộ name", style: .centered)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { refetchButton }
                }
                .environment(\.sheetPageBack, { session.stage = .search })
        }
    }

    private var refetchButton: some View {
        Button {
            session.refetch()
        } label: {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                .frame(width: HeaderMetrics.iconFrameWidth, height: HeaderMetrics.iconFrameHeight, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .disabled(session.fetchState == .loading || session.run == nil)
        .accessibilityLabel("Lấy lại bộ name")
    }

    private func reviewSheet(for pack: NameSourcePack) -> some View {
        ReaderAINameReviewSheet(
            names: session.reviewNames(packId: pack.id),
            bookId: bookId,
            onSave: { items, isName, mode in save(items, isName: isName, mode: mode, packId: pack.id) },
            onBlockName: { item, scope in block(item, scope: scope) },
            onUnblockName: { item, scope in unblock(item, scope: scope) },
            onNamesChange: { names in session.updateReviewNames(names) },
            onBack: { session.leaveReview() }
        )
        .nameSource(NameSourceReviewContext(
            title: pack.displayTitle,
            rulesRevision: session.rulesRevision,
            openRules: { showingRules = true },
            currentNames: { session.reviewNames(packId: pack.id) }
        ))
    }

    private func close() {
        session.persist()
        session.cancel()
        dismiss()
    }

    /// Lưu như Lọc name local (`AIHarnessService.saveExtractedEntries`, ba cách lưu đã chọn ở popup của màn duyệt). Bấm Lưu
    /// ⇒ về danh sách bộ ngay; xong ⇒ thẻ bộ ghi "✓ Đã lưu N" + toast.
    private func save(_ items: [AIExtractedName], isName: Bool, mode: DataImportMode, packId: String) {
        let bid = bookId
        session.leaveReview()
        Task {
            let result = await AIHarnessService.shared.saveExtractedEntries(items, bookId: bid, isName: isName, mode: mode)
            await MainActor.run {
                let targetName = isName ? "Name riêng" : "VietPhrase riêng"
                guard let result else {
                    ToastManager.shared.show(message: "Lưu vào \(targetName) thất bại", type: .error)
                    return
                }
                session.markSaved(result.saved, packId: packId)
                let toast = ReaderAINameReviewSheet.savedToast(result, targetName: targetName)
                ToastManager.shared.show(message: toast.message, type: toast.type)
                AppLogger.shared.log("🧩 [NameSource] Lưu \(result.saved) name vào \(targetName)")
            }
        }
    }

    /// Thùng rác › "Không phải name · riêng truyện / mọi truyện" — như `LocalNameFilterSheet.block`.
    private func block(_ item: AIExtractedName, scope: LocalNameFilter.BlockScope) -> Bool {
        let term = item.original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return false }
        let error: String?
        switch scope {
        case .book: error = LocalNameFilterBookBlocklistStore.shared.add(term, bookId: bookId)
        case .common: error = LocalNameFilterBlocklistStore.shared.add(term)
        }
        if let error {
            ToastManager.shared.show(message: error, type: .error)
            return false
        }
        let note = scope == .book ? "riêng truyện" : "mọi truyện"
        ToastManager.shared.show(message: "Đã thêm \(term) vào “Không phải name” (\(note))", type: .success)
        return true
    }

    /// ↶ của hàng gạch vì "Không phải name" — như `LocalNameFilterSheet.unblock`.
    private func unblock(_ item: AIExtractedName, scope: LocalNameFilter.BlockScope) -> Bool {
        let term = item.original.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return true }
        let error: String?
        switch scope {
        case .book: error = LocalNameFilterBookBlocklistStore.shared.remove(term, bookId: bookId)
        case .common: error = LocalNameFilterBlocklistStore.shared.remove(term)
        }
        if let error {
            ToastManager.shared.show(message: error, type: .error)
            return false
        }
        let note = scope == .book ? "riêng truyện" : "mọi truyện"
        ToastManager.shared.show(message: "Đã gỡ \(term) khỏi “Không phải name” (\(note))", type: .success)
        return true
    }
}
