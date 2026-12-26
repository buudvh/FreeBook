import SwiftUI

/// Sheet "Thuyết minh" (ngăn kéo `⋯` của trình phát). Chọn là áp dụng ngay cho phim đang phát.
struct VideoDubbingSheet: View {
    private let engine = VideoDubbingEngine.shared

    @State private var options: [CloneSampleSynthesizer.Option] = []
    @State private var hasLoaded = false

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
        .task { await loadVoices() }
    }

    // MARK: - Các mục

    private var voiceSection: some View {
        Section {
            if options.isEmpty {
                Text(hasLoaded ? "Chưa có giọng offline nào" : "Đang tìm giọng…")
                    .foregroundStyle(.secondary)
            } else {
                Picker("Trình đọc", selection: engineBinding) {
                    ForEach(engineTitles, id: \.self) { Text($0).tag($0) }
                }
                Picker("Giọng", selection: voiceBinding) {
                    ForEach(options.filter { $0.engineTitle == selected?.engineTitle }) { option in
                        Text(option.voiceName).tag(option.id)
                    }
                }
            }
        } header: {
            SectionHelpHeader("Giọng đọc", paragraphs: [
                "Danh sách chỉ gồm giọng chạy ngay trên máy. Giọng chưa có ở đây thì tải ở phần giọng đọc của truyện.",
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

    private var selected: CloneSampleSynthesizer.Option? {
        VideoDubbingVoices.resolve(id: engine.settings.voiceOptionId, in: options)
    }

    private var engineTitles: [String] {
        var seen = Set<String>()
        return options.map(\.engineTitle).filter { seen.insert($0).inserted }
    }

    private var engineBinding: Binding<String> {
        Binding(
            get: { selected?.engineTitle ?? "" },
            set: { title in
                guard title != selected?.engineTitle,
                      let first = options.first(where: { $0.engineTitle == title }) else { return }
                engine.update { $0.voiceOptionId = first.id }
            }
        )
    }

    private var voiceBinding: Binding<String> {
        Binding(
            get: { selected?.id ?? "" },
            set: { id in engine.update { $0.voiceOptionId = id } }
        )
    }

    /// Danh mục đọc đĩa ngoài main ⇒ lấy lại sau một nhịp cho đủ giọng.
    private func loadVoices() async {
        VideoDubbingVoices.reload()
        options = VideoDubbingVoices.ready()
        try? await Task.sleep(nanoseconds: 600_000_000)
        guard !Task.isCancelled else { return }
        options = VideoDubbingVoices.ready()
        hasLoaded = true
    }
}
