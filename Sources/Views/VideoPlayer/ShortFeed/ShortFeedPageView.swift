import SwiftData
import SwiftUI

/// Một trang (toàn màn) của feed video ngắn: hình (trình phát / trang nhúng / bìa), trạng thái (vòng xoay, ▶ khi người
/// dùng dừng, lỗi + "Thử lại" / "Mở link lỗi") và lớp chữ + nút (`ShortFeedPageOverlay`).
///
/// - Chạm một lần ⇒ dừng / phát; chạm đúp ⇒ lưu lên Kệ (khai **trước** chạm một lần — `exclusively(before:)`).
/// - Trang nhúng (`VideoEmbedWebView`) chỉ dựng ở trang đang xem, chừa dải trên / dưới để vẫn vuốt được sang trang khác
///   (trang web nuốt cử chỉ kéo dọc); không gắn cử chỉ chạm của trang (trang web tự xử lý chạm).
struct ShortFeedPageView: View {
    let model: ShortFeedModel
    let entry: ShortFeedEntry
    let isCurrent: Bool
    let textStore: ExtensionTextTranslationStore
    let safeInsets: EdgeInsets
    let onOpenErrorLink: (SourceErrorLink) -> Void
    let onInfo: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var showsSavedBurst = false

    /// Dải trên / dưới của trang nhúng để vuốt (ngoài khung trang web).
    private static let embedTopBand: CGFloat = 64
    private static let embedBottomBand: CGFloat = 150

    var body: some View {
        let state = model.pageStates[entry.id] ?? .idle
        ZStack {
            Color.black
            media(state)
            status(state)
            ShortFeedPageOverlay(
                title: DisplayTextFormatter.titleCase(textStore.text(entry.name, kind: .meta)),
                description: entry.description.isEmpty ? "" : textStore.text(entry.description, kind: .meta),
                isSaved: model.savedIds.contains(entry.id),
                isSaving: model.savingIds.contains(entry.id),
                showsProgress: isCurrent,
                progress: model.progress,
                bottomInset: safeInsets.bottom,
                onSave: save,
                onInfo: onInfo
            )
            savedBurst
        }
        .clipped()
        .contentShape(Rectangle())
        .gesture(tapGesture, including: isEmbed(state) ? .subviews : .all)
        .onAppear { model.refreshSaved(entry.id, in: modelContext) }
    }

    // MARK: - Hình

    @ViewBuilder
    private func media(_ state: ShortFeedModel.PageState) -> some View {
        switch state {
        case .player(let isReady):
            ZStack {
                if let slot = model.playerSlot(for: entry.id) {
                    ShortFeedPlayerSurface(layerView: slot.layerView)
                }
                if !isReady { cover }
            }
        case .embed(let content):
            ZStack {
                cover.opacity(0.35)
                if isCurrent {
                    VideoEmbedWebView(
                        content: content,
                        pauseRequest: model.embedPauseToken,
                        extensionPackageId: model.source.packageId,
                        isMuted: model.isMuted,
                        autoplays: model.shouldPlay(entry.id),
                        onMutedByPage: { if $0 != model.isMuted { model.toggleMute() } }
                    )
                        .padding(.top, safeInsets.top + Self.embedTopBand)
                        .padding(.bottom, safeInsets.bottom + Self.embedBottomBand)
                }
            }
        case .idle, .resolving:
            cover
        case .failed:
            cover.opacity(0.35)
        }
    }

    @ViewBuilder
    private var cover: some View {
        if !entry.cover.isEmpty {
            RemoteCoverImage(
                url: entry.cover,
                referer: ExtensionHostResolver.nonEmpty(entry.coverReferer),
                contentMode: .fit,
                placeholderSymbol: "play.rectangle"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
        }
    }

    // MARK: - Trạng thái

    @ViewBuilder
    private func status(_ state: ShortFeedModel.PageState) -> some View {
        switch state {
        case .idle, .resolving:
            if isCurrent { spinner }
        case .player(let isReady):
            if !isReady {
                if isCurrent { spinner }
            } else if isCurrent, model.isUserPaused {
                Image(systemName: "play.fill")
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .shadow(color: .black.opacity(0.5), radius: 4)
                    .allowsHitTesting(false)
            }
        case .embed:
            EmptyView()
        case .failed(let message, let link):
            errorPanel(message: message, link: link)
        }
    }

    private var spinner: some View {
        ProgressView()
            .controlSize(.large)
            .tint(.white)
            .allowsHitTesting(false)
    }

    private func errorPanel(message: String, link: SourceErrorLink?) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 30, weight: .semibold))
            Text(message)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .lineLimit(4)
            VStack(spacing: 10) {
                Button("Thử lại") { model.retry(entry.id) }
                    .buttonStyle(.appFilled)
                if let link {
                    Button("Mở link lỗi") { onOpenErrorLink(link) }
                        .buttonStyle(.bordered)
                        .tint(.white)
                }
            }
            .frame(width: 200)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 32)
    }

    // MARK: - Chạm

    private func isEmbed(_ state: ShortFeedModel.PageState) -> Bool {
        if case .embed = state { return true }
        return false
    }

    private var tapGesture: some Gesture {
        TapGesture(count: 2)
            .onEnded { saveByDoubleTap() }
            .exclusively(before: TapGesture(count: 1).onEnded { model.togglePlay() })
    }

    private func save() {
        model.save(entry.id, modelContainer: modelContext.container)
    }

    private func saveByDoubleTap() {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { showsSavedBurst = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(.easeOut(duration: 0.25)) { showsSavedBurst = false }
        }
        save()
    }

    /// Phản hồi chạm đúp: biểu tượng "đã ở kệ" bật lên giữa màn rồi mờ đi.
    private var savedBurst: some View {
        AppGlyph.bookCheck.image(size: 84)
            .foregroundStyle(.green)
            .shadow(color: .black.opacity(0.4), radius: 6)
            .scaleEffect(showsSavedBurst ? 1 : 0.6)
            .opacity(showsSavedBurst ? 1 : 0)
            .allowsHitTesting(false)
    }
}
