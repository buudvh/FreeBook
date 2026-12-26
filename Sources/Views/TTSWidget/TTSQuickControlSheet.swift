import SwiftUI

/// Sheet **điều khiển nhanh TTS** (1.3.806) — mở từ nửa viên đĩa nghe (`MediaDiscSheetHost`,
/// 1.3.808; nửa viên dính mép từ 1.3.858), khuôn `AudioQuickControlSheet` của nhạc: cao vừa nội dung, vuốt xuống để đóng (không nút chỉ để đóng),
/// nền kính theo cài đặt **ngăn kéo** (`DrawerGlassSheetBackground`, luôn tông tối ⇒ nội dung vẽ ở `colorScheme` tối).
///
/// Nội dung:
/// - Hàng đầu: đĩa bìa truyện xoay (`TTSCoverView`, góc chung `TTSWidgetCoverRotation` với mặt đĩa nghe) · tên
///   truyện + tên chương (`TTSWidgetBarInfoReader`, đã dịch theo phiên TTS) · ⏱ (đang hẹn ⇒ màu nhấn + thời gian còn lại;
///   chạm mở **popup Hẹn giờ giữa màn** `TTSSleepTimerPopup` — 2026-12-05; đang hẹn ⇒ viên "Hủy" ngay cạnh, 1.3.816). Chạm
///   **khối bìa + tên** ⇒ mở chương đang đọc (`onOpenReader`, chỗ gọi đóng sheet rồi mới mở).
/// - Câu đang đọc + vạch tiến độ chương + "N/M" đoạn ở bên phải (1.3.817; `TTSQuickControlNowReadingBlock`, chỉ khối này vẽ
///   lại theo từng đoạn) + badge mức nhiệt của máy ở bên trái (`TTSThermalBadge`, 1.3.931). Vạch kéo được để tua theo đoạn
///   (2026-11-19, `TTSParagraphSeekBar`). Chạm **câu đang đọc** ⇒ như chạm khối bìa + tên (anh Bửu 2026-12-01).
/// - Chọn chương ở Mục lục (sheet lớp hai) ⇒ TTS chuyển chương, đóng sheet Mục lục **xong** mới báo `onOpenChapter` (chỗ gọi
///   đóng sheet này rồi đưa Reader tới đầu chương đó — không đóng sheet cha lúc sheet con còn trượt xuống).
/// - Chương trước · ⏪ đoạn trước · ⏯ · ⏩ đoạn kế · chương kế (`jumpToAdjacentChapter` / `skipBackward` / `pause`/`resume` /
///   `skipForward`).
/// - Hàng dưới: Mục lục (sheet riêng `TTSQuickChapterListSheet`, nấc cố định 0,88) · Giọng đọc (Cài đặt TTS **toàn màn**,
///   `fullScreenCover` — 2026-12-05) · Tốc độ (số đang dùng; chạm ⇒ **popup Tốc độ phát giữa màn** `TTSSpeedPopup`) · Dừng
///   (đỏ, chỗ gọi dừng hẳn; 1.3.818 đổi từ "Tắt đọc"). Kiểu icon to trên, chữ nhỏ dưới (`actionButton`).
///
/// Hẹn giờ, Tốc độ và Mục lục **tách màn** (2026-12-05, anh Bửu: mở từ sheet này thì "màn hình dưới luôn bị thu nhỏ lại …
/// khi đóng sheet có độ giật"): sheet Hẹn giờ · mục lục cũ mở được tới toàn màn ⇒ iOS đẩy sheet này lùi ra sau. Nay hẹn
/// giờ / tốc độ là popup trên `fullScreenCover` nền trong, Mục lục dừng ở 0,88 — không lớp nào chạm nấc toàn màn. Cả ba gắn
/// ở gốc `body` (sheet con trình bày từ gốc sheet ngoài).
struct TTSQuickControlSheet: View {
    /// Chạm khối bìa + tên / câu đang đọc: mở chương đang đọc (chỗ gọi đóng sheet trước).
    let onOpenReader: () -> Void
    /// Chọn một chương ở Mục lục (TTS đã chuyển chương, sheet Mục lục đã đóng): chỗ gọi đóng sheet rồi đưa Reader tới chương đó.
    let onOpenChapter: (Int) -> Void
    /// "Dừng": dừng hẳn TTS (đĩa thu lại, sheet đóng theo).
    let onStop: () -> Void

    /// App đang hoạt động ⇒ đĩa đầu sheet được xoay. Sheet trình bày từ cửa sổ riêng của đĩa nghe (1.3.808) nên không
    /// dựa `scenePhase` (không chắc lan tới cây SwiftUI của cửa sổ UIKit riêng — cùng lý do `AudioPlayerScreen`, 1.3.797).
    @State private var isAppActive = UIApplication.shared.applicationState != .background
    @StateObject private var ttsState = TTSWidgetStateReader()
    @StateObject private var info = TTSWidgetBarInfoReader()
    @StateObject private var coverLoader = TTSCoverImageLoader()
    @State private var showingTimerPopup = false
    @State private var showingSpeedPopup = false
    @State private var showingChapterList = false
    /// Chương vừa chọn ở Mục lục — chờ sheet Mục lục đóng xong rồi mới báo `onOpenChapter`.
    @State private var pendingChapterIndex: Int?
    @State private var showingSettings = false
    @State private var showingMusic = false
    /// Tên tiếng nền đang bật (nhãn nút "Nhạc nền"), `nil` ⇒ đang tắt.
    @State private var musicTitle: String?

    var body: some View {
        content
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.top, 26)
            .padding(.bottom, 12)
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                isAppActive = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                isAppActive = false
            }
            .environment(\.colorScheme, .dark)
            // Cao vừa nội dung, một nấc: đĩa nghe trình bày bằng sheet **đo trước** (1.3.1193, `.premeasuredSheet` của
            // `MediaDiscSheetHost`) ⇒ trượt lên đúng chiều cao ngay lần đầu. Hai dòng dưới chỉ cho đường lùi `.sheet`.
            .premeasuredFallbackFitted("Sheet nghe truyện")
            .appAccentTint()
            .premeasuredFallbackChrome()
            .sheet(isPresented: $showingChapterList, onDismiss: chapterListDidDismiss) {
                Group {
                    TTSQuickChapterListSheet(onOpenChapter: { index in
                        pendingChapterIndex = index
                        showingChapterList = false
                    })
                }
                .appGlassSheet()
            }
            .sheet(isPresented: $showingMusic, onDismiss: refreshMusicTitle) {
                TTSMusicSheet(bookId: ttsState.snapshot.playingBookId).appGlassSheet()
            }
            .ttsSleepTimerPopup(isPresented: $showingTimerPopup)
            .ttsSpeedPopup(isPresented: $showingSpeedPopup)
            // "Giọng đọc" ⇒ Cài đặt TTS **toàn màn** (2026-12-05, anh Bửu: "cho giọng đọc hiển thị full màn, kiểu giống AI
            // ấy"): sheet `.large` cũ chồng lên sheet này ⇒ iOS đẩy sheet nghe lùi ra sau (thu nhỏ), đóng thì giật. Cover phủ
            // kín, đóng bằng ⌄ trước tiêu đề, sheet nghe đứng yên bên dưới. Giữ tông tối của sheet nghe (anh chọn "Tối như
            // hiện giờ") — ghi tường minh để không phụ thuộc việc environment có lan vào cover hay không.
            .fullScreenCover(isPresented: $showingSettings) {
                settingsSheet
                    .environment(\.colorScheme, .dark)
            }
            .onAppear {
                refreshCover()
                refreshMusicTitle()
            }
            .onChange(of: ttsState.snapshot.playingBookId) { _, _ in
                refreshCover()
                refreshMusicTitle()
            }
            .onChange(of: ttsState.snapshot.playingCoverUrl) { _, _ in refreshCover() }
    }

    private var content: some View {
        VStack(spacing: 0) {
            headerRow
            TTSQuickControlNowReadingBlock(onTapQuote: onOpenReader)
                .padding(.top, 14)
            transportRow
                .padding(.top, 10)
            actionRow
                .padding(.top, 12)
        }
    }

    // MARK: - Hàng đầu

    /// Khối bìa + tên là một nút: chạm ⇒ mở chương đang đọc.
    private var headerRow: some View {
        HStack(spacing: 12) {
            Button(action: onOpenReader) {
                HStack(spacing: 12) {
                    TTSCoverView(
                        image: coverLoader.image,
                        size: 52,
                        rotationState: TTSWidgetCoverRotation.shared.state,
                        isRotating: ttsState.snapshot.isPlaying && isAppActive
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text(info.bookTitle.isEmpty ? "Đang đọc truyện" : info.bookTitle)
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(info.chapterLine.isEmpty ? " " : info.chapterLine)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Mở chương đang đọc")
            HStack(spacing: 4) {
                timerButton
                if isTimerOn {
                    cancelTimerButton
                }
            }
        }
    }

    private var isTimerOn: Bool { ttsState.snapshot.timerMode != .off }

    /// ⏱: chưa hẹn ⇒ chỉ icon; đang hẹn ⇒ icon + thời gian còn lại màu nhấn (cùng chữ với viên hẹn giờ của thanh TTS).
    /// Khung nút header 36×38, icon canh phải ⇒ chưa hẹn (nút ngoài cùng) thì icon chạm lề; đang hẹn thì viên "Hủy" là vật
    /// ngoài cùng. `minWidth` chứ không cố định: đang hẹn thì nhãn dài theo thời gian còn lại.
    private var timerButton: some View {
        Button {
            showingTimerPopup = true
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "timer")
                    .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                if isTimerOn {
                    Text(ttsState.snapshot.sleepTimerBadgeText)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }
            }
            .foregroundStyle(isTimerOn ? Color.accentColor : Color.primary)
            .frame(minWidth: HeaderMetrics.iconFrameWidth, minHeight: HeaderMetrics.iconFrameHeight, alignment: .trailing)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isTimerOn ? "Hẹn giờ tắt: còn \(ttsState.snapshot.sleepTimerBadgeText)" : "Hẹn giờ tắt")
    }

    /// "Hủy" ngay cạnh ⏱ khi đang hẹn (1.3.816, anh Bửu) — huỷ hẹn giờ tắt mà không phải mở popup Hẹn giờ; cùng kiểu viên
    /// "Hủy" ở header popup (`TTSSleepTimerPopup`).
    private var cancelTimerButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                TTSManager.shared.cancelSleepTimer()
            }
        } label: {
            Text("Hủy")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.red)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.red.opacity(0.12)))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hủy hẹn giờ tắt")
        .transition(.scale.combined(with: .opacity))
    }

    // MARK: - Điều khiển

    /// Chương trước · đoạn trước · ⏯ · đoạn kế · chương kế (2026-11-11, anh Bửu duyệt mockup): hai nút chương ở hai đầu
    /// ngoài cùng, icon có vạch (`backward.end.fill` / `forward.end.fill`, như "bài trước / sau" của sheet nhạc) để khác nút
    /// đoạn; chia đều hàng bằng `Spacer` như `AudioTransportControls(.full)`. Không có chương đó trong hàng đợi ⇒ mờ, tắt.
    private var transportRow: some View {
        HStack(spacing: 0) {
            chapterButton(
                systemImage: "backward.end.fill",
                label: "Chương trước",
                isEnabled: info.hasPreviousChapter
            ) {
                TTSManager.shared.jumpToAdjacentChapter(forward: false)
            }
            Spacer(minLength: 0)
            transportButton(systemImage: "backward.fill", label: "Đoạn trước") {
                TTSManager.shared.skipBackward()
            }
            Spacer(minLength: 0)
            Button(action: togglePlayback) {
                Image(systemName: ttsState.snapshot.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.black)
                    .frame(width: 60, height: 60)
                    .background(Circle().fill(Color.white))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(ttsState.snapshot.isPlaying ? "Tạm dừng" : "Phát tiếp")
            Spacer(minLength: 0)
            transportButton(systemImage: "forward.fill", label: "Đoạn kế") {
                TTSManager.shared.skipForward()
            }
            Spacer(minLength: 0)
            chapterButton(
                systemImage: "forward.end.fill",
                label: "Chương kế",
                isEnabled: info.hasNextChapter
            ) {
                TTSManager.shared.jumpToAdjacentChapter(forward: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Nút chương: icon 20 pt (nhỏ hơn nút đoạn 22 pt), trắng 85%, khung 44 pt.
    private func chapterButton(
        systemImage: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.85))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    private func transportButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func togglePlayback() {
        let manager = TTSManager.shared
        if manager.isPlaying {
            manager.pause()
        } else {
            manager.resume()
        }
    }

    // MARK: - Hàng dưới

    /// Mục lục · Giọng đọc · Tốc độ · Nhạc nền · Dừng (2026-12-05, anh Bửu duyệt mockup: "đổi cách hiển thị các nút này kiểu
    /// icon to phía trên, chữ nhỏ phía dưới căn đều vừa đủ icon"; Nhạc nền thêm 2026-12-26): năm cột rộng bằng nhau, mỗi nút là vòng tròn nền mờ ôm icon +
    /// nhãn nhỏ bên dưới — hàng cao cố định (50 + 5 + 13). "Tốc độ" hiện số tốc độ phát đang dùng thay icon (đọc qua
    /// `TTSWidgetStateReader`), chạm ⇒ popup Tốc độ phát.
    private var actionRow: some View {
        HStack(spacing: 0) {
            actionButton(title: "Mục lục") {
                showingChapterList = true
            } icon: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 22, weight: .semibold))
            }
            actionButton(title: "Giọng đọc") {
                showingSettings = true
            } icon: {
                Image(systemName: "waveform")
                    .font(.system(size: 22, weight: .semibold))
            }
            actionButton(
                title: "Tốc độ",
                accessibilityLabel: "Tốc độ phát",
                accessibilityValue: TTSSpeedPopup.label(ttsState.snapshot.speed)
            ) {
                showingSpeedPopup = true
            } icon: {
                Text(TTSSpeedPopup.label(ttsState.snapshot.speed))
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 4)
            }
            actionButton(
                title: musicTitle ?? "Nhạc nền",
                accessibilityLabel: "Nhạc nền",
                accessibilityValue: musicTitle ?? "Tắt"
            ) {
                showingMusic = true
            } icon: {
                Image(systemName: "music.note")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(musicTitle == nil ? Color.primary : Color.accentColor)
            }
            actionButton(title: "Dừng", isDestructive: true) {
                onStop()
            } icon: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 20, weight: .semibold))
            }
        }
        .buttonStyle(.plain)
    }

    /// Vòng tròn 50 pt nền mờ theo màu chữ (không tô nền đặc màu nhấn) + nhãn 11 pt; cột chia đều hàng, cả cột là vùng chạm.
    /// `isDestructive` ("Dừng") ⇒ icon, nền, nhãn đỏ.
    private func actionButton<Icon: View>(
        title: String,
        isDestructive: Bool = false,
        accessibilityLabel: String? = nil,
        accessibilityValue: String = "",
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let tint: Color = isDestructive ? .red : .primary
        let iconView = icon()
        return Button(action: action) {
            VStack(spacing: 5) {
                iconView
                    .foregroundStyle(tint)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(tint.opacity(isDestructive ? 0.16 : 0.12)))
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(isDestructive ? tint : tint.opacity(0.8))
                    .lineLimit(1)
                    .frame(height: 13)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityValue(accessibilityValue)
    }

    @ViewBuilder
    private var settingsSheet: some View {
        if let container = MediaDiscWindowManager.shared.modelContainer {
            TTSSettingsSheet()
                .modelContainer(container)
        } else {
            TTSSettingsSheet()
        }
    }

    /// Sheet Mục lục đã đóng hẳn: có chương vừa chọn ⇒ báo chỗ gọi (đóng sheet này rồi đưa Reader tới chương đó).
    private func chapterListDidDismiss() {
        guard let index = pendingChapterIndex else { return }
        pendingChapterIndex = nil
        onOpenChapter(index)
    }

    private func refreshMusicTitle() {
        let config = TTSMusicStore.shared.config(bookId: ttsState.snapshot.playingBookId)
        musicTitle = config.isEnabled ? TTSMusicLibrary.title(soundId: config.soundId) : nil
    }

    private func refreshCover() {
        coverLoader.load(
            bookId: ttsState.snapshot.playingBookId,
            coverURL: ttsState.snapshot.playingCoverUrl
        )
    }
}
