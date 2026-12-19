import SwiftUI

/// Khối **"Tạo từ giọng TTS khác"** trong sheet nhân bản giọng (VieNeu Nano/Turbo, DongLao — 1.3.1394):
/// chọn trình + giọng nguồn (ext online, Siri, mọi trình offline đã sẵn sàng), sửa đoạn văn mẫu
/// (mặc định theo trình đích, lưu lần sửa cuối), bấm tạo ⇒ `CloneSampleSynthesizer` tổng hợp thành
/// file mẫu và trả về sheet qua `onSample` để nghe lại + lưu clone như file chọn tay. Giọng chưa tải
/// hiện lý do và không tự tải; online chỉ gọi mạng khi bấm tạo.
struct CloneSampleSourceSection: View {
    let target: CloneSampleSynthesizer.Target
    /// Sheet đang lưu clone / thu âm ⇒ khoá khối này.
    let isBusy: Bool
    /// Giọng nguồn đang chọn đổi (nạp danh sách / đổi trình / đổi giọng) — sheet tự điền tên
    /// clone từ `voiceName` khi `isNameResolved` (ext chưa nạp danh sách thì không điền tên giả).
    let onSelectionChange: (CloneSampleSynthesizer.Option?) -> Void
    let onSample: (CloneSampleSynthesizer.Result) -> Void
    let onError: (String) -> Void

    @State private var options: [CloneSampleSynthesizer.Option] = []
    @State private var selectedId = ""
    @State private var text = ""
    @State private var isCreating = false
    @State private var createdLabel = ""
    @State private var createTask: Task<Void, Never>?
    /// Khoá lựa chọn đã báo lần cuối — nạp lại danh sách mà lựa chọn không đổi thì không báo
    /// lại (tránh tự điền lại tên anh vừa xoá trắng).
    @State private var lastNotifiedKey = "\u{0}"

    private var engines: [String] {
        var seen: [String] = []
        for option in options where !seen.contains(option.engineTitle) {
            seen.append(option.engineTitle)
        }
        return seen
    }

    private var selected: CloneSampleSynthesizer.Option? {
        options.first { $0.id == selectedId } ?? options.first
    }

    private var engineBinding: Binding<String> {
        Binding(
            get: { selected?.engineTitle ?? "" },
            set: { engine in
                if let first = options.first(where: { $0.engineTitle == engine }) {
                    selectedId = first.id
                    notifySelectionChange()
                }
            }
        )
    }

    private var voiceBinding: Binding<String> {
        Binding(
            get: { selected?.id ?? "" },
            set: {
                selectedId = $0
                notifySelectionChange()
            }
        )
    }

    private var words: Int { CloneSampleSynthesizer.wordCount(text) }
    private var estimated: Double { CloneSampleSynthesizer.estimatedSeconds(text) }
    private var isTooShort: Bool {
        words < target.minimumWords || estimated < target.minimumSeconds
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Picker("Trình nguồn", selection: engineBinding) {
                ForEach(engines, id: \.self) { engine in
                    Text(engine).tag(engine)
                }
            }
            .glassSheetCell()
            Picker("Giọng nguồn", selection: voiceBinding) {
                ForEach(options.filter { $0.engineTitle == selected?.engineTitle }) { option in
                    Text(option.voiceName).tag(option.id)
                }
            }
            .glassSheetCell()
            if let selected {
                LabeledContent(
                    "Nguồn",
                    value: selected.notReadyReason ?? selected.detail
                )
                .font(.footnote)
                .foregroundColor(selected.isReady ? .secondary : .orange)
                .glassSheetCell()
            }
            TextEditor(text: $text)
                .frame(minHeight: 84)
                .disabled(isCreating || isBusy)
                .glassSheetCell()
            HStack {
                Text("\(words) từ · khoảng \(Self.seconds(estimated))")
                    .font(.footnote)
                    .foregroundColor(isTooShort ? .orange : .secondary)
                    .monospacedDigit()
                Spacer()
                Button("Đoạn mặc định") {
                    text = target.defaultText
                }
                .font(.footnote)
                .disabled(isCreating || isBusy)
            }
            .glassSheetCell()
            if isTooShort {
                Text("Đoạn văn hơi ngắn so với trình đích (nên từ \(target.minimumWords) từ, "
                    + "khoảng \(Self.seconds(target.minimumSeconds))) — mẫu ngắn giọng clone dễ kém giống.")
                    .font(.footnote)
                    .foregroundColor(.orange)
                    .glassSheetCell()
            }
            if isCreating {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(selected?.isOnline == true ? "Đang tạo mẫu (online)…" : "Đang tạo mẫu…")
                        .font(.subheadline)
                    Spacer()
                    Button(role: .destructive) {
                        createTask?.cancel()
                    } label: {
                        Label("Huỷ", systemImage: "stop.fill")
                    }
                    .buttonStyle(.borderless)
                }
                .glassSheetCell()
            } else {
                Button {
                    create()
                } label: {
                    Label(
                        createdLabel.isEmpty ? "Tạo mẫu từ giọng này" : "Tạo lại mẫu",
                        systemImage: "wand.and.stars"
                    )
                    .glassSheetCell()
                }
                .buttonStyle(.borderless)
                .disabled(isBusy || selected?.isReady != true
                    || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            if !createdLabel.isEmpty, !isCreating {
                LabeledContent("Đã tạo mẫu", value: createdLabel)
                    .font(.footnote)
                    .glassSheetCell()
            }
        }
        .onAppear { reload() }
        .onChange(of: target) { _, newTarget in
            text = newTarget.text
        }
        .onChange(of: text) { _, newText in
            target.saveText(newText)
        }
        .onDisappear {
            createTask?.cancel()
        }
    }

    private func reload() {
        if text.isEmpty { text = target.text }
        SiriVoiceList.shared.reload()
        NghiVoiceDirectory.shared.reload()
        VieNeuVoiceDirectory.shared.reload()
        VttsImportedVoiceRepository.shared.reload()
        options = CloneSampleSourceCatalog.options()
        if selected == nil {
            selectedId = options.first(where: \.isReady)?.id ?? options.first?.id ?? ""
        }
        notifySelectionChange()
        // Danh mục đọc đĩa ngoài main (Nghi/VieNeu/Siri) — nạp lại một nhịp sau cho đủ giọng.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            let fresh = CloneSampleSourceCatalog.options()
            options = fresh
            if !fresh.contains(where: { $0.id == selectedId }) {
                selectedId = fresh.first(where: \.isReady)?.id ?? fresh.first?.id ?? ""
            }
            notifySelectionChange()
        }
    }

    private func notifySelectionChange() {
        let current = selected
        let key = current.map { "\($0.id)|\($0.voiceName)|\($0.isNameResolved)" } ?? ""
        guard key != lastNotifiedKey else { return }
        lastNotifiedKey = key
        onSelectionChange(current)
    }

    private func create() {
        guard let selected, selected.isReady else {
            onError(selected?.notReadyReason ?? "Chưa chọn giọng nguồn.")
            return
        }
        target.saveText(text)
        isCreating = true
        createdLabel = ""
        let sampleText = text
        createTask = Task { @MainActor in
            do {
                let result = try await CloneSampleSynthesizer.synthesize(selected, text: sampleText)
                guard !Task.isCancelled else {
                    try? FileManager.default.removeItem(at: result.url)
                    isCreating = false
                    return
                }
                isCreating = false
                createdLabel = "\(result.sourceLabel) · \(Self.seconds(result.seconds))"
                onSample(result)
            } catch is CancellationError {
                isCreating = false
                onError("Đã huỷ tạo mẫu.")
            } catch {
                isCreating = false
                onError("Tạo mẫu thất bại: \(error.localizedDescription)")
            }
        }
    }

    private static func seconds(_ value: Double) -> String {
        String(format: "%.0f s", value)
    }
}
