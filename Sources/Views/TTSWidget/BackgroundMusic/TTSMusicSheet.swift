import SwiftUI
import UniformTypeIdentifiers

/// Sheet "Nhạc nền", mở từ hàng nút dưới của `TTSQuickControlSheet`. Đổi gì là nghe ngay (`TTSMusicPlayer.refresh`).
struct TTSMusicSheet: View {
    let bookId: String

    @State private var config: TTSMusicConfig
    @State private var isBookOnly: Bool
    @State private var customSounds = TTSMusicLibrary.customSounds()
    @State private var showingPicker = false

    init(bookId: String) {
        self.bookId = bookId
        _config = State(initialValue: TTSMusicStore.shared.config(bookId: bookId))
        _isBookOnly = State(initialValue: TTSMusicStore.shared.isBookOnly(bookId: bookId))
    }

    var body: some View {
        NavigationStack {
            Form { Group {
                soundSection
                volumeSection
                optionSection
            }.glassSheetRows() }
            .pageTitle("Nhạc nền")
            .fittedSheet("Nhạc nền TTS", fallbackHeight: 640, allowsLarge: false, followsContent: true)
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
        .onChange(of: config) { _, newConfig in
            TTSMusicStore.shared.save(newConfig, bookId: bookId)
            TTSMusicPlayer.shared.refresh()
        }
    }

    // MARK: - Các mục

    private var soundSection: some View {
        Section {
            Toggle("Phát nhạc nền khi nghe truyện", isOn: $config.isEnabled)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(TTSMusicSound.builtIn + customSounds) { sound in
                    soundTile(sound)
                }
                TTSMusicTile(title: "Thêm file", systemImage: "doc.badge.plus", isSelected: false) {
                    showingPicker = true
                }
            }
            .padding(.vertical, 6)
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
                "File nhạc của anh nằm trong máy, không vào bản sao lưu. Nhấn giữ ô file để xoá."
            ])
        }
    }

    @ViewBuilder
    private func soundTile(_ sound: TTSMusicSound) -> some View {
        let tile = TTSMusicTile(
            title: sound.title, systemImage: sound.systemImage, isSelected: config.soundId == sound.id
        ) {
            config.soundId = sound.id
            config.isEnabled = true
        }
        if sound.isCustom {
            tile.contextMenu {
                Button("Xoá file", systemImage: "trash", role: .destructive) { delete(sound) }
            }
        } else {
            tile
        }
    }

    // MARK: - Hành động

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
            try TTSMusicLibrary.delete(sound)
        } catch {
            AppLogger.shared.log("❌ [TTSMusic] Không xoá được file nhạc: \(error.localizedDescription)")
            ToastManager.shared.show(message: "Không xoá được file nhạc", type: .error)
            return
        }
        customSounds = TTSMusicLibrary.customSounds()
        if config.soundId == sound.id { config.soundId = TTSMusicSound.builtIn[0].id }
    }
}
