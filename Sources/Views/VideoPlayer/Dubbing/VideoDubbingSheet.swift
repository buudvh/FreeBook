import SwiftUI

/// Sheet "Thuyết minh" (ngăn kéo `⋯` của trình phát). Chọn là áp dụng ngay cho phim đang phát.
struct VideoDubbingSheet: View {
    private let engine = VideoDubbingEngine.shared

    @State private var selection = TTSSourceVoiceSelection(allowsOnline: false) { ready in
        VideoDubbingVoices.resolve(id: VideoDubbingEngine.shared.settings.voiceOptionId, in: ready)
    }

    var body: some View {
        NavigationStack {
            Form { Group {
                voiceSection
                volumeSection
                timingSection
            }.glassSheetRows() }
            .pageTitle("Thuyết minh")
            .fittedSheet("Thuyết minh phim", fallbackHeight: 560)
        }
        .preferredColorScheme(.dark)
        .appAccentTint()
        .presentationDragIndicator(.visible)
        .onChange(of: selection.selected) { _, option in applyVoice(option) }
    }

    // MARK: - Các mục

    private var voiceSection: some View {
        Section {
            TTSSourceVoiceRows(selection: selection, segmentKey: "ttsReaderPickerSegment.dubbing")
        } header: {
            SectionHelpHeader("Giọng đọc", paragraphs: [
                "Chỉ dùng được giọng chạy ngay trên máy. Giọng chưa tải thì bấm hàng giọng rồi bấm nút tải.",
                "Máy phải đọc kịp phim, nên chọn giọng nhẹ nếu thấy nhiều câu bị bỏ qua."
            ])
        }
    }

    private var volumeSection: some View {
        Section("Âm lượng") {
            volumeRow("Giọng thuyết minh", value: \.voiceVolume, range: 0.1...1)
            volumeRow("Tiếng phim khi đang đọc", value: \.filmVolume, range: 0...1)
        }
    }

    private var timingSection: some View {
        Section {
            LabeledContent("Khi câu quá dài", value: "Đọc nhanh hơn, tối đa 1.6x")
            Toggle("Ẩn chữ phụ đề khi thuyết minh", isOn: Binding(
                get: { engine.settings.hidesSubtitles },
                set: { value in engine.update { $0.hidesSubtitles = value } }
            ))
        } header: {
            SectionHelpHeader("Khớp với phim", paragraphs: [
                "Câu nào vẫn trễ quá 2 giây thì bỏ qua để không lệch với phim."
            ])
        }
    }

    private func volumeRow(
        _ title: String,
        value: WritableKeyPath<VideoDubbingSettings, Double>,
        range: ClosedRange<Double>
    ) -> some View {
        let percent = "\(Int((engine.settings[keyPath: value] * 100).rounded()))%"
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                Spacer()
                Text(percent)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .accessibilityHidden(true)
            Slider(
                value: Binding(
                    get: { engine.settings[keyPath: value] },
                    set: { newValue in engine.update { $0[keyPath: value] = newValue } }
                ),
                in: range,
                step: 0.05
            )
            .accessibilityLabel(title)
            .accessibilityValue(percent)
        }
    }

    // MARK: - Giọng

    /// Giọng chưa tải thì chưa đổi: phim vẫn đọc bằng giọng cũ tới khi giọng mới dùng được.
    private func applyVoice(_ option: CloneSampleSynthesizer.Option?) {
        guard selection.isUserChosen, let option, option.isReady else { return }
        engine.update { $0.voiceOptionId = option.id }
    }
}
