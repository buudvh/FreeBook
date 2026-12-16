import SwiftData
import SwiftUI

/// Màn feed video ngắn dọc (reels): mỗi trang một video toàn màn, vuốt lên / xuống đổi trang (`ScrollView` dọc, phân
/// trang, `scrollPosition` ⇒ `ShortFeedModel.select`). Thanh trên: ✕ đóng, tiêu đề (phim ngắn nhiều tập), tắt / bật tiếng.
///
/// - Không ghi gì vào thư viện khi vuốt; lưu lên Kệ chỉ khi bấm nút lưu / chạm đúp (toast hiện ở đây theo
///   `ShortFeedModel.saveNotice`).
/// - Chữ (tên, mô tả) đi `ExtensionTextTranslationStore` như Khám phá của nguồn.
/// - Màn che đĩa nghe (`.mediaDiscAnchor(.blocker)`); bìa mờ theo cài đặt Mờ bìa NSFW của nguồn.
/// - Công tắc NSFW tắt trong lúc đang xem feed của nguồn NSFW ⇒ đóng feed (như `closesWhenNsfwHidden` — gốc UIKit
///   không có `dismiss` của SwiftUI nên tự theo dõi).
struct ShortFeedScreen: View {
    let model: ShortFeedModel
    let onClose: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var scrolledId: String?
    @State private var didOpen = false
    @State private var textStore = ExtensionTextTranslationStore()
    @State private var errorLink: SourceErrorLink?
    @State private var errorLinkEntryId: String?
    @AppStorage(RepositoryFilterPolicy.includeNsfwDefaultsKey) private var includeNsfw = false
    @State private var sawNsfwOn = false
    private let isNsfwSource: Bool

    private static let roundButtonSize: CGFloat = 38
    private static let selectDelay: Duration = .milliseconds(150)

    init(model: ShortFeedModel, onClose: @escaping () -> Void) {
        self.model = model
        self.onClose = onClose
        isNsfwSource = RepositoryFilterPolicy.isNsfwSource(packageId: model.source.packageId)
    }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            ZStack(alignment: .top) {
                ScrollViewReader { reader in
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            ForEach(model.entries) { entry in
                                page(entry, insets: insets)
                                    .containerRelativeFrame([.horizontal, .vertical])
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $scrolledId, anchor: .center)
                    .scrollIndicators(.hidden)
                    .ignoresSafeArea()
                    .onAppear { openInitialPage(reader) }
                }
                topBar
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        // `scrollPosition` đổi giữa lúc kéo (trang qua nửa màn), không chờ dừng ⇒ chờ một nhịp ngắn: kéo quá nửa rồi kéo
        // về không bắt đầu nạp / phát trang kia (nguồn Legado có thể mở trình duyệt / hỏi mã ở trang hiện).
        .task(id: scrolledId) {
            try? await Task.sleep(for: Self.selectDelay)
            guard !Task.isCancelled else { return }
            model.select(scrolledId)
        }
        .onChange(of: model.requestedScrollId) { _, id in
            guard let id else { return }
            withAnimation(.easeInOut(duration: 0.3)) { scrolledId = id }
        }
        .onChange(of: model.saveNotice?.id) { _, _ in showSaveNotice() }
        .task { refreshTextStore() }
        .onChange(of: TranslationDisplayRevision.shared.value) { _, _ in refreshTextStore() }
        .onAppear {
            if includeNsfw { sawNsfwOn = true }
            closeIfNsfwHidden()
        }
        .onChange(of: includeNsfw) { _, isOn in
            if isOn {
                sawNsfwOn = true
            } else {
                closeIfNsfwHidden()
            }
        }
        .errorLinkBrowser(link: $errorLink, packageId: model.source.packageId) {
            if let id = errorLinkEntryId { model.retry(id) }
        }
        .mediaDiscAnchor(.blocker)
        .nsfwCoverContext(isNsfwSource)
    }

    private func page(_ entry: ShortFeedEntry, insets: EdgeInsets) -> some View {
        ShortFeedPageView(
            model: model,
            entry: entry,
            isCurrent: entry.id == model.currentId,
            textStore: textStore,
            safeInsets: insets,
            onOpenErrorLink: { link in
                errorLinkEntryId = entry.id
                errorLink = link
            },
            onInfo: { openWatchScreen(entry.id) }
        )
    }

    // MARK: - Thanh trên

    private var topBar: some View {
        HStack(spacing: 4) {
            roundButton(systemName: "xmark", label: "Đóng") { close() }
            if let id = model.currentId, let title = model.headerTitle(for: id) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .padding(.leading, 8)
            }
            Spacer(minLength: 0)
            roundButton(
                systemName: model.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                label: model.isMuted ? "Bật tiếng" : "Tắt tiếng"
            ) { model.toggleMute() }
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 4)
    }

    private func roundButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: Self.roundButtonSize, height: Self.roundButtonSize)
                .background(Circle().fill(Color.black.opacity(0.35)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Hành động

    private func openInitialPage(_ reader: ScrollViewProxy) {
        guard !didOpen else { return }
        didOpen = true
        model.start()
        guard let id = model.initialId else { return }
        scrolledId = id
        reader.scrollTo(id, anchor: .top)
    }

    private func close() {
        model.shutdown()
        onClose()
    }

    /// Nút ⓘ: màn xem phim của video mở **đè lên** feed. Không tự gọi `coverBegan`: `ShortFeedHostingController.present`
    /// báo che đúng lúc màn được trình bày và dò lúc nó rời đi (presenter bỏ cuộc thì feed không bị chặn mãi).
    private func openWatchScreen(_ id: String) {
        guard let request = model.watchRequest(for: id), !request.detailUrl.isEmpty else { return }
        VideoWatchPresenter.present(request, modelContainer: modelContext.container)
    }

    private func showSaveNotice() {
        guard let notice = model.saveNotice else { return }
        model.saveNotice = nil
        switch notice.outcome {
        case .added:
            let name = DisplayTextFormatter.titleCase(textStore.text(notice.title, kind: .meta))
            ToastManager.shared.show(message: "Đã thêm \"\(name.isEmpty ? "video" : name)\" vào kệ", type: .success)
        case .alreadyOnShelf:
            ToastManager.shared.show(message: "Video đã có trên kệ", type: .info)
        case .failed(let message):
            ToastManager.shared.show(message: "Chưa thêm được vào kệ: \(message)", type: .error)
        }
    }

    private func refreshTextStore() {
        let packageId = model.source.packageId
        let config = DiscoveryView.textStoreConfiguration(
            packageId: packageId,
            isChineseSourceHint: ExtensionLibraryRepository.snapshot(packageId: packageId)?.isChineseSource
        )
        textStore.update(options: config.options, request: config.request)
    }

    private func closeIfNsfwHidden() {
        guard isNsfwSource, sawNsfwOn, !includeNsfw else { return }
        sawNsfwOn = false
        AppLogger.shared.log("[NSFW] Công tắc NSFW vừa tắt ⇒ đóng feed video ngắn của nguồn NSFW")
        DispatchQueue.main.async { close() }
    }
}
