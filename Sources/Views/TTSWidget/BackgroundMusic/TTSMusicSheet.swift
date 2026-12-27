import SwiftUI
import UniformTypeIdentifiers

/// Sheet "Nhạc nền", mở từ hàng nút dưới của `TTSQuickControlSheet`. Đổi gì là nghe ngay (`TTSMusicPlayer.refresh`).
/// Bấm một tiếng chưa có trên máy thì tải rồi phát (`TTSMusicDownloader`).
struct TTSMusicSheet: View {
    /// Khung lưới cao cố định cho mọi nhóm (đổi nhóm không giật sheet), để lộ nửa hàng thứ tư cho biết còn cuộn được.
    private static let gridHeight = TTSMusicTile.height * 3.4 + 30

    let bookId: String

    private let downloader = TTSMusicDownloader.shared
    @State private var group: TTSMusicGroup
    @State private var config: TTSMusicConfig
    @State private var isBookOnly: Bool
    @State private var customSounds = TTSMusicLibrary.customSounds()
    @State private var showingPicker = false

    init(bookId: String) {
        self.bookId = bookId
        let config = TTSMusicStore.shared.config(bookId: bookId)
        _config = State(initialValue: config)
        _group = State(initialValue: TTSMusicTrack.find(config.soundId)?.group ?? .custom)
        _isBookOnly = State(initialValue: TTSMusicStore.shared.isBookOnly(bookId: bookId))
    }

    var body: some View {
        NavigationStack {
            Form { Group {
                soundSection
                volumeSection
                optionSection
                Section {
                    NavigationLink("Nguồn nhạc và giấy phép") { TTSMusicCreditsView() }
                }
            }.glassSheetRows() }
            .pageTitle("Nhạc nền")
            // Tiêu đề 60 + ô bật 60 + chip và lưới 420 + âm lượng 160 + tuỳ chọn 160 + nguồn nhạc 80.
            .fittedSheet("Nhạc nền TTS theo nhóm", fallbackHeight: 940, allowsLarge: false, followsContent: true)
        }
        .environment(\.colorScheme, .dark)
        .appAccentTint()
        .presentationDragIndicator(.visible)
        .background {
            DocumentPickerPresenter(
                isPresented: $showingPicker,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: false,
                onPick: importFiles,
                onCancel: nil
            )
        }
        .onChange(of: config) { oldConfig, newConfig in
            TTSMusicStore.shared.save(newConfig, bookId: bookId)
            TTSMusicPlayer.shared.refresh()
            if newConfig.isEnabled, !oldConfig.isEnabled || newConfig.soundId != oldConfig.soundId {
                downloadIfNeeded(newConfig.soundId)
            }
        }
    }

    // MARK: - Các mục

    @ViewBuilder
    private var soundSection: some View {
        Section {
            Toggle("Phát nhạc nền khi nghe truyện", isOn: $config.isEnabled)
        }
        Section {
            TTSMusicGroupBar(selection: $group)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(sounds) { sound in
                        soundTile(sound)
                    }
                    if group == .custom {
                        TTSMusicTile(title: "Thêm file", systemImage: "doc.badge.plus", isSelected: false) {
                            showingPicker = true
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .id(group)
            .frame(height: Self.gridHeight)
            .overlay {
                if sounds.isEmpty, group == .downloaded {
                    Text("Chưa tải tiếng nào").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .listRowSeparator(.hidden)
    }

    private var sounds: [TTSMusicSound] {
        switch group {
        case .custom: return customSounds
        case .downloaded: return TTSMusicSound.online.filter { downloader.downloadedIds.contains($0.id) }
        default: return TTSMusicSound.online.filter { $0.group == group }
        }
    }

    private var volumeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Âm lượng nhạc nền")
                    Spacer()
                    Text("\(Int((config.volume * 100).rounded()))%")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .accessibilityHidden(true)
                Slider(value: $config.volume, in: 0.05...1, step: 0.05)
                    .accessibilityLabel("Âm lượng nhạc nền")
                    .accessibilityValue("\(Int((config.volume * 100).rounded()))%")
            }
            Toggle("Nhỏ dần trước khi hẹn giờ tắt", isOn: $config.fadesBeforeSleepTimer)
        }
    }

    private var optionSection: some View {
        Section {
            Toggle("Dừng nhạc khi tạm dừng đọc", isOn: $config.pausesWithReading)
            Toggle("Chỉ dùng cho truyện này", isOn: Binding(get: { isBookOnly }, set: setBookOnly))
                .disabled(bookId.isEmpty)
        } header: {
            SectionHelpHeader("Tuỳ chọn", paragraphs: [
                "Nhỏ dần: nhạc nhỏ dần trong phút cuối của hẹn giờ theo phút. Hẹn theo chương thì nhạc tắt cùng lúc với giọng đọc.",
                "Chỉ dùng cho truyện này: truyện này có tiếng nền và âm lượng riêng, truyện khác không phát nhạc theo.",
                "Tiếng nền tải một lần, sau đó nghe không cần mạng. Nhấn giữ ô đã tải để xoá khỏi máy (trừ ô đang chọn).",
                "File nhạc của anh nằm trong máy, không vào bản sao lưu. Nhấn giữ ô file để xoá."
            ])
        }
    }

    @ViewBuilder
    private func soundTile(_ sound: TTSMusicSound) -> some View {
        let isSelected = config.soundId == sound.id
        let tile = TTSMusicTile(
            title: sound.title, systemImage: sound.group.systemImage, status: status(of: sound), isSelected: isSelected
        ) {
            if isSelected, config.isEnabled {
                downloadIfNeeded(sound.id)
            } else {
                config.soundId = sound.id
                config.isEnabled = true
            }
        }
        if sound.isCustom || (!isSelected && downloader.downloadedIds.contains(sound.id)) {
            tile.contextMenu {
                Button(sound.isCustom ? "Xoá file" : "Xoá khỏi máy", systemImage: "trash", role: .destructive) {
                    delete(sound)
                }
            }
        } else {
            tile
        }
    }

    private func status(of sound: TTSMusicSound) -> String {
        if downloader.downloadingIds.contains(sound.id) { return "Đang tải…" }
        guard !sound.isCustom, !downloader.downloadedIds.contains(sound.id) else { return "" }
        let megabytes = Double(TTSMusicTrack.downloadBytes[sound.id] ?? 0) / 1_000_000
        return "↓ " + String(format: "%.1f", megabytes).replacingOccurrences(of: ".", with: ",") + " MB"
    }

    // MARK: - Hành động

    private func downloadIfNeeded(_ soundId: String) {
        guard TTSMusicTrack.find(soundId) != nil, !downloader.downloadedIds.contains(soundId) else { return }
        Task {
            guard case .failure = await downloader.download(id: soundId) else { return }
            ToastManager.shared.show(message: "Không tải được nhạc nền, bấm lại ô đó để thử lại", type: .error)
        }
    }

    private func setBookOnly(_ isOn: Bool) {
        TTSMusicStore.shared.setBookOnly(isOn, bookId: bookId)
        isBookOnly = isOn
        TTSMusicPlayer.shared.refresh()
    }

    private func importFiles(_ urls: [URL]) {
        guard let url = urls.first else { return }
        do {
            let sound = try TTSMusicLibrary.importFile(from: url)
            customSounds = TTSMusicLibrary.customSounds()
            config.soundId = sound.id
            config.isEnabled = true
        } catch {
            AppLogger.shared.log("❌ [TTSMusic] Không thêm được file nhạc: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không mở được file nhạc này", type: .error)
        }
    }

    private func delete(_ sound: TTSMusicSound) {
        do {
            if sound.isCustom {
                try TTSMusicLibrary.delete(sound)
            } else {
                try downloader.delete(id: sound.id)
            }
        } catch {
            AppLogger.shared.log("❌ [TTSMusic] Không xoá được file nhạc: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không xoá được file nhạc", type: .error)
            return
        }
        customSounds = TTSMusicLibrary.customSounds()
        if config.soundId == sound.id { config.soundId = TTSMusicConfig().soundId }
    }
}
