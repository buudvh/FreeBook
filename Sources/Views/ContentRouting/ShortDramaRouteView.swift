import SwiftData
import SwiftUI

/// Đích của router cho **phim ngắn nhiều tập** (sách có dấu `ShortDramaBookStore`): mở feed dọc mỗi tập một trang, đúng tập
/// + giây đã xem (`ShortDramaFeedSource.prepare`).
///
/// Màn này chỉ là **màn giữ chỗ** nền đen: feed trình bày bằng UIKit (`ShortFeedPresenter`) đè lên nó để giữ nguyên dò
/// màn che của nút ⓘ, khoá dọc và dò đóng của `ShortFeedHostingController`. Người dùng đóng feed ⇒ feed gỡ không hiệu ứng
/// rồi màn này đóng (`onClose`, hoặc `dismiss` của `fullScreenCover`).
///
/// - Hai chỗ đứng: trong `fullScreenCover` của router (`BookContentDestination`, `onClose == nil`) và trong màn xem phim đã
///   chuyển sang feed (`VideoWatchHandoffHost`, `onClose` đóng màn của presenter).
/// - Máy chưa có danh sách tập (sách có dấu nhưng mục lục chưa lưu) ⇒ ở cover thì lùi về màn xem phim
///   (`VideoWatchRouteView`): màn đó tải mục lục rồi tự chuyển lại sang feed; ở màn xem phim đã chuyển thì báo lỗi.
/// - Mở trong cover lúc máy đang ngang (rủi ro 7 của plan) ⇒ xin dọc ngay khi hiện.
struct ShortDramaRouteView: View {
    let launch: BookContentLaunch
    /// `nil` ⇒ đóng bằng `dismiss` của cover chứa màn này.
    var onClose: (() -> Void)? = nil
    /// Thiếu danh sách tập thì lùi về màn xem phim (chỉ lối router — màn xem phim vừa chuyển sang đây thì không lùi lại).
    var fallsBackToWatch = true

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var phase: Phase = .loading
    @State private var hasStarted = false
    /// Người dùng đóng màn (✕) / màn bị gỡ trong lúc dựng feed ⇒ không trình bày feed nữa.
    @State private var opening = OpeningToken()

    private final class OpeningToken {
        var isCancelled = false
    }

    private enum Phase: Equatable {
        case loading
        case presented
        case watchFallback
        case failed(String)
    }

    var body: some View {
        Group {
            if phase == .watchFallback {
                VideoWatchRouteView(launch: launch)
            } else {
                placeholder
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: start)
        .onDisappear { if phase == .loading { opening.isCancelled = true } }
    }

    private var placeholder: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch phase {
            case .loading:
                ProgressView().tint(.white)
            case .failed(let message):
                VStack(spacing: 16) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                    Button("Đóng", action: close)
                        .buttonStyle(.appFilled)
                }
                .padding(.horizontal, 32)
            case .presented, .watchFallback:
                EmptyView()
            }
        }
        .overlay(alignment: .topLeading) {
            if phase != .presented {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .padding(.leading, HeaderMetrics.horizontalMargin)
                .accessibilityLabel("Đóng")
            }
        }
        .preferredColorScheme(.dark)
    }

    private func start() {
        guard !hasStarted else { return }
        hasStarted = true
        ReaderSessionRestoreStore.recordOpened(bookId: launch.bookId)
        if VideoOrientationLock.isInterfaceLandscape {
            ShortFeedHostingController.requestPortrait()
        }
        let container = modelContext.container
        let token = opening
        Task { @MainActor in
            let prepared = await ShortDramaFeedSource.prepare(launch: launch, modelContainer: container)
            guard !token.isCancelled else {
                AppLogger.shared.log("🎬 [ShortDrama] Màn giữ chỗ đã đóng trước khi feed dựng xong ⇒ không mở feed")
                return
            }
            guard let prepared else {
                if fallsBackToWatch {
                    phase = .watchFallback
                } else {
                    AppLogger.shared.log("❌ [ShortDrama] Không dựng được feed phim ngắn nhiều tập (bookId=\(launch.bookId))")
                    phase = .failed("Không mở được danh sách tập của phim này.")
                }
                return
            }
            phase = .presented
            ShortFeedPresenter.present(
                source: prepared.source,
                entries: prepared.entries,
                startId: prepared.startId,
                modelContainer: container,
                startsPaused: ReaderSessionRestoreStore.consumePausedVideoStart(bookId: launch.bookId),
                onUserClose: close,
                onGiveUp: { phase = .failed("Không mở được feed phim ngắn. Thử lại sau.") }
            )
        }
    }

    private func close() {
        opening.isCancelled = true
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }
}
