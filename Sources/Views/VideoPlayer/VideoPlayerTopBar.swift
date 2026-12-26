import SwiftUI

/// Thanh trên của trình phát — **chỉ biểu tượng**, chữ duy nhất là tên phim + tập.
///
/// Trái: thu nhỏ, đóng. Phải: ⏱ hẹn giờ tắt (chỉ khi đang hẹn, số phút còn lại như số tốc độ — chạm mở sheet), tốc độ
/// (`gauge…`, bung menu 0.5–2×, chỉ hiện số nhỏ khi khác 1×), Vừa/Lấp đầy/Phóng
/// (`aspectratio`), khoá xoay (khi ngang, hoặc khi đang khoá — khoá ở ngang rồi bấm Xoay dọc thì vẫn còn nút để mở
/// khoá), phụ đề, Cửa sổ nhỏ (thay nút Hình trong hình từ 1.3.751), server, `⋯`. Màn dọc hẹp nên khung hình và server dồn vào
/// ngăn kéo `⋯` (server còn có hàng chip dưới khung phim). Chất lượng (HLS nhiều mức) luôn nằm trong `⋯`. Hẹn giờ tắt
/// (`MediaSleepTimerSheet`, `VideoPlayerController.showsSleepTimerSheet`) mở từ hàng "Hẹn giờ tắt" của `⋯` hoặc badge ⏱.
/// "Thêm tập này vào playlist" của `⋯` mở `PlaylistAddSheet` (`VideoPlayerController.playlistAddRequest`).
/// Phụ đề đã dịch ⇒ nút phụ đề thành menu kiểu hiển thị (`subtitleMenu`); "Dịch phụ đề" của `⋯` mở
/// `MediaCaptionTranslationSheet` (`VideoPlayerController.showsCaptionTranslationSheet`).
struct VideoPlayerTopBar: View {
    let session: VideoPlaybackSession
    let controller: VideoPlayerController
    let isLandscape: Bool
    let onMinimize: () -> Void
    let onClose: () -> Void
    /// Thu thành cửa sổ phim nhỏ trong app (`VideoMiniPlayerWindowManager`).
    let onMiniPlayer: () -> Void

    @State private var showingMoreMenu = false // Ngăn kéo `⋯`
    /// Hàng đầu ngăn kéo `⋯` — cùng khoá với Cài đặt › Đọc & Nghe (`VideoAutoplayPolicy`).
    @AppStorage(VideoAutoplayPolicy.defaultsKey) private var autoplayOnOpen = VideoAutoplayPolicy.defaultValue
    /// Hàng thứ hai ngăn kéo `⋯` — cùng khoá với Cài đặt › Đọc & Nghe › Video & âm thanh (`VideoAutoNextPolicy`).
    @AppStorage(VideoAutoNextPolicy.defaultsKey) private var autoNextSuggest = VideoAutoNextPolicy.defaultValue
    /// Kiểu hiện phụ đề có bản dịch — cùng khoá với `VideoSubtitleOverlay`.
    @AppStorage(MediaCaptionDisplayMode.videoDefaultsKey) private var subtitleDisplayMode = MediaCaptionDisplayMode.defaultValue

    var body: some View {
        HStack(spacing: 6) {
            // Cặp nút trái đứng sát nhau (`HeaderButtonMetrics`); cụm nút phải giữ khoảng cách 6 của thanh. Lưới header
            // chung (1.3.1017): ⌄ ngoài cùng trái và `⋯` ngoài cùng phải canh icon vào lề `HeaderMetrics`.
            HStack(spacing: HeaderButtonMetrics.pairSpacing) {
                VideoPlayerIconButton(
                    systemName: "chevron.down",
                    label: "Thu nhỏ trình phát",
                    width: HeaderButtonMetrics.pairIconWidth,
                    alignment: .leading,
                    action: onMinimize
                )
                VideoPlayerIconButton(
                    systemName: "xmark",
                    label: "Đóng trình phát",
                    width: HeaderButtonMetrics.pairIconWidth,
                    action: onClose
                )
            }

            HeaderTitleBlock(
                title: session.displayBookTitle,
                subtitle: session.currentEpisodeLabel,
                titleColor: .white,
                subtitleColor: .white.opacity(0.7)
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            if session.sleepTimer.isActive {
                sleepTimerBadge
            }
            if session.hasAppControls {
                speedMenu
                if isLandscape, session.embedContent == nil {
                    gravityMenu
                }
            }
            if isLandscape || controller.isOrientationLocked {
                VideoPlayerIconButton(
                    systemName: controller.isOrientationLocked ? "lock.rotation" : "lock.rotation.open",
                    label: controller.isOrientationLocked ? "Mở khoá xoay" : "Khoá xoay",
                    isActive: controller.isOrientationLocked
                ) {
                    controller.toggleOrientationLock()
                }
            }
            if !session.hasAppControls {
                EmptyView() // trang nhúng đang dùng nút của trang ⇒ phụ đề cũng của trang
            } else if session.hasTranslatedSubtitles {
                subtitleMenu
            } else if session.hasSubtitles {
                VideoPlayerIconButton(
                    systemName: session.subtitlesEnabled ? "captions.bubble.fill" : "captions.bubble",
                    label: session.subtitlesEnabled ? "Tắt phụ đề" : "Bật phụ đề"
                ) {
                    session.toggleSubtitles()
                    controller.showControls()
                }
            }
            // Phim nhúng trang không vào được cửa sổ nhỏ (trang web chết cùng màn).
            if session.embedContent == nil {
                VideoPlayerIconButton(systemName: "pip.enter", label: "Cửa sổ nhỏ", action: onMiniPlayer)
            }
            if isLandscape, session.hasSourceChoices {
                Menu {
                    serverPicker
                } label: {
                    VideoPlayerIconLabel(systemName: "server.rack")
                }
                .accessibilityLabel("Chọn server")
            }
            moreMenu
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .frame(height: 44)
        // Ngăn kéo cao toàn màn, bám mép phải cả khi nằm ngang; tông tối riêng nên đọc rõ trên khung phim.
        .sideDrawerMenu(isPresented: $showingMoreMenu, title: "Tuỳ chọn trình phát") { moreMenuItems }
    }

    // MARK: - Menu

    private var speedMenu: some View {
        Menu {
            ForEach(VideoPlaybackSession.playbackRates, id: \.self) { rate in
                checkmarkButton(Self.rateLabel(rate), isSelected: rate == session.playbackRate) {
                    session.setPlaybackRate(rate)
                }
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                VideoPlayerIconLabel(systemName: "gauge.with.dots.needle.67percent")
                if session.playbackRate != 1 {
                    Text(Self.rateLabel(session.playbackRate))
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 3)
                        .background(Capsule().fill(Color.white))
                        .offset(x: 2, y: -2)
                }
            }
        }
        .accessibilityLabel("Tốc độ phát")
    }

    /// Phụ đề đã có bản dịch (`hasTranslatedSubtitles`) ⇒ nút phụ đề thành menu: Tắt phụ đề · Gốc · Bản dịch · Song ngữ.
    /// Chọn một kiểu là bật lại phụ đề; kiểu nhớ toàn app (`MediaCaptionDisplayMode.videoDefaultsKey`).
    private var subtitleMenu: some View {
        Menu {
            checkmarkButton("Tắt phụ đề", isSelected: !session.subtitlesEnabled) {
                session.setSubtitlesEnabled(false)
                controller.showControls()
            }
            ForEach(MediaCaptionDisplayMode.allCases) { mode in
                checkmarkButton(mode.title, isSelected: session.subtitlesEnabled && mode == subtitleDisplayMode) {
                    subtitleDisplayMode = mode
                    session.setSubtitlesEnabled(true)
                    controller.showControls()
                }
            }
        } label: {
            VideoPlayerIconLabel(systemName: session.subtitlesEnabled ? "captions.bubble.fill" : "captions.bubble")
        }
        .accessibilityLabel("Phụ đề")
    }

    /// ⏱ + số phút còn lại (chữ nhỏ trên nền trắng như số tốc độ; view lá `MediaSleepTimerCountdownText` để thanh không vẽ
    /// lại mỗi giây). Chạm mở sheet hẹn giờ.
    private var sleepTimerBadge: some View {
        Button {
            controller.showsSleepTimerSheet = true
        } label: {
            ZStack(alignment: .bottomTrailing) {
                VideoPlayerIconLabel(systemName: "timer")
                MediaSleepTimerCountdownText(timer: session.sleepTimer, compact: true)
                    .font(.system(size: 9, weight: .heavy))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 3)
                    .background(Capsule().fill(Color.white))
                    .offset(x: 2, y: -2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(session.sleepTimer.modeSummary.map { "Hẹn giờ tắt: \($0)" } ?? "Hẹn giờ tắt")
    }

    private var gravityMenu: some View {
        Menu {
            gravityPicker
        } label: {
            VideoPlayerIconLabel(systemName: "aspectratio")
        }
        .accessibilityLabel("Khung hình")
    }

    private var gravityPicker: some View {
        ForEach(VideoPlayerController.Gravity.allCases) { gravity in
            checkmarkButton(gravity.title, isSelected: gravity == controller.gravity) {
                controller.setGravity(gravity)
            }
        }
    }

    /// Tập có bản tải ⇒ "Bản tải" đứng đầu (+ "Trực tuyến" khi chưa nạp server — `VideoPlaybackSession+Offline`).
    @ViewBuilder
    private var serverPicker: some View {
        if session.hasOfflineCopy {
            checkmarkButton("Bản tải", isSelected: session.isPlayingOffline) {
                session.playOffline()
            }
            if session.servers.isEmpty {
                checkmarkButton("Trực tuyến", isSelected: false) {
                    session.playOnline()
                }
            }
        }
        ForEach(Array(session.servers.enumerated()), id: \.offset) { index, server in
            checkmarkButton(
                server.title.isEmpty ? "Server \(index + 1)" : server.title,
                isSelected: index == session.selectedServerIndex
            ) {
                session.selectServer(at: index)
            }
        }
    }

    /// Mục menu có dấu tích ở lựa chọn hiện tại (thay `Picker` để hành động đi thẳng qua `Button`).
    @ViewBuilder
    private func checkmarkButton(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            if isSelected {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    /// Nút `⋯` bật ngăn kéo `moreMenuItems` (gắn ở thân thanh này — thanh chỉ mờ đi khi tự ẩn, không rời cây view).
    /// `ellipsis.circle` như mọi nút menu (1.3.1017), ngoài cùng phải nên canh icon vào lề.
    private var moreMenu: some View {
        Button {
            showingMoreMenu = true
        } label: {
            VideoPlayerIconLabel(systemName: "ellipsis.circle", alignment: .trailing)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Thêm")
    }

    /// Đầu ngăn kéo: công tắc "Tự phát khi mở phim", "Tự sang phim đề xuất" và "Tự bỏ qua mở đầu / kết thúc" (theo tiện
    /// ích — `VideoAutoSkipDrawerRow`; lưới chỉ dành cho chọn một-trong-nhiều),
    /// rồi "Hẹn giờ tắt" (mở sheet; ẩn khi đang nhúng trang app chưa điều khiển được mà chưa hẹn),
    /// "Dùng nút của trang" (phim nhúng — `VideoEmbedPageControlsRow`).
    /// Sau đó ba menu con cũ (Khung hình / Server / Chất lượng) ⇒ ba lưới
    /// chọn 3 cột (`VideoPlayerOptionGrid`): bấm là áp dụng ngay, ngăn kéo vẫn mở.
    @ViewBuilder
    private var moreMenuItems: some View {
        let showsGravity = !isLandscape && session.embedContent == nil
        let showsServers = !isLandscape && session.hasSourceChoices
        // HLS từ 2 mức trở lên (`VideoPlaybackSession+Quality`); chọn = trần chất lượng, mạng yếu vẫn có thể thấp hơn.
        // Danh sách chỉ xoá khi item mới vào ⇒ chặn thêm lúc nhúng trang / không có item để không hiện mục cũ.
        let showsQuality = session.embedContent == nil && session.hasPlayableItem && !session.qualityOptions.isEmpty
        SideDrawerToggleRow("Tự phát khi mở phim", systemImage: "play.circle", isOn: $autoplayOnOpen)
        SideDrawerToggleRow("Tự sang phim đề xuất", systemImage: "forward.end.circle", isOn: $autoNextSuggest)
        VideoAutoSkipDrawerRow(packageId: session.launch?.extensionPackageId, isAvailable: session.embedContent == nil && session.launch != nil)
        if session.embedContent == nil || session.canControlEmbed || session.sleepTimer.isActive {
            SideDrawerActionRow("Hẹn giờ tắt", systemImage: "timer", detail: session.sleepTimer.modeSummary ?? "Tắt") {
                controller.showsSleepTimerSheet = true
            }
        }
        VideoEmbedPageControlsRow(session: session)
        // Khi phim có phụ đề mềm hoặc đang đọc phụ đề cứng (không xét đã dịch hay chưa: đây là chỗ bật dịch cho nguồn không tự
        // nhận tiếng Trung). "Từ điển truyện" như Reader / truyện tranh: phim đang phát luôn có `Book` (ẩn) nên luôn mở được.
        if session.hasSubtitles || VideoHardSubtitleEngine.shared.isEnabled, let launch = session.launch {
            SideDrawerActionRow(
                "Dịch phụ đề",
                systemImage: "character.bubble",
                detail: MediaCaptionTranslator.shouldTranslate(bookId: launch.bookId, packageId: launch.extensionPackageId)
                    ? "Đang bật" : "Đang tắt"
            ) {
                controller.showsCaptionTranslationSheet = true
            }
            SideDrawerActionRow("Từ điển truyện", systemImage: "book.closed") {
                controller.showsBookDictionarySheet = true
            }
        }
        // Phụ đề in sẵn trong hình (OCR) — khác "Dịch phụ đề" ở trên (phụ đề mềm VTT/SRT của tiện ích).
        VideoHardSubtitleDrawerRow(session: session, controller: controller)
        VideoDubbingDrawerRow(session: session, controller: controller)
        SideDrawerDivider()
        if showsGravity {
            SideDrawerSectionHeader("Khung hình")
            VideoPlayerOptionGrid(options: VideoPlayerController.Gravity.allCases.map { gravity in
                VideoPlayerOptionGrid.Option(id: gravity.rawValue, title: gravity.title, isSelected: gravity == controller.gravity) {
                    controller.setGravity(gravity)
                }
            })
        }
        if showsServers {
            SideDrawerSectionHeader("Server")
            VideoPlayerOptionGrid(options: serverOptions)
        }
        if showsQuality {
            SideDrawerSectionHeader("Chất lượng · \(session.appliedQuality?.title ?? "Tự động")")
            VideoPlayerOptionGrid(options: qualityOptions)
        }
        if showsGravity || showsServers || showsQuality {
            SideDrawerDivider()
        }
        downloadItems
        if session.currentEpisode != nil {
            SideDrawerActionRow("Thêm tập này vào playlist", systemImage: "text.badge.plus") {
                controller.playlistAddRequest = PlaylistItemMapper.addRequestForCurrentEpisode(of: session)
            }
        }
        SideDrawerActionRow("Tải lại", systemImage: "arrow.clockwise") { session.retry() }
        if session.canTryAnotherServer {
            SideDrawerActionRow("Thử server khác", systemImage: "arrow.triangle.2.circlepath") { session.tryAnotherServer() }
        }
        SideDrawerDivider()
        SideDrawerActionRow("Đóng trình phát", systemImage: "xmark", role: .destructive, action: onClose)
    }

    /// Bản lưới của `serverPicker` cho ngăn kéo (menu Server lúc nằm ngang vẫn dùng `serverPicker`) — cùng danh sách ô
    /// với lưới Server của màn xem (`VideoServerOptions`).
    private var serverOptions: [VideoPlayerOptionGrid.Option] {
        VideoServerOptions.make(session: session)
    }

    /// "Tự động" + từng mức HLS (cao → thấp); ô chọn theo `appliedQuality` — mức đã nhớ không có ở phim này (mọi mức
    /// đều cao hơn) thì đang áp Tự động ⇒ ô "Tự động" sáng.
    private var qualityOptions: [VideoPlayerOptionGrid.Option] {
        let automatic = VideoPlayerOptionGrid.Option(id: "auto", title: "Tự động", isSelected: session.appliedQuality == nil) {
            session.selectQuality(nil)
        }
        return [automatic] + session.qualityOptions.map { option in
            VideoPlayerOptionGrid.Option(
                id: option.id,
                title: option.title,
                isSelected: option == session.appliedQuality
            ) {
                session.selectQuality(option)
            }
        }
    }

    /// "Tải tập này" (hoặc "Xoá bản tải tập này" khi đã tải) và "Tải nhiều tập…" (sheet tải của màn hình). Phim nhập từ
    /// file không có nhóm này (`isLocalMedia`).
    @ViewBuilder
    private var downloadItems: some View {
        if let episode = session.currentEpisode, !session.isLocalMedia {
            let actions = VideoEpisodeDownloadActions(session: session)
            if actions.isDownloaded(episode) {
                SideDrawerActionRow("Xoá bản tải tập này", systemImage: "trash", role: .destructive) {
                    actions.deleteDownload(episode)
                }
            } else {
                SideDrawerActionRow("Tải tập này", systemImage: "arrow.down.circle") { actions.download(episode) }
            }
            SideDrawerActionRow("Tải nhiều tập…", systemImage: "square.and.arrow.down.on.square") {
                controller.showsBatchDownloadSheet = true
            }
        }
    }

    static func rateLabel(_ rate: Float) -> String {
        let text = rate == rate.rounded() ? String(Int(rate)) : String(format: "%g", Double(rate))
        return "\(text)×"
    }
}
