import AVFoundation
import Combine
import SwiftUI
import UniformTypeIdentifiers

/// **Sheet "Nhân bản giọng" DongLao** — đồng bộ khuôn UI clone giọng VieNeu
/// (`VieNeuVoiceCloneSheet`, anh Bửu 2026-12-19): segmented "Thu âm" | "Chọn file" →
/// "Mẫu giọng" (thu/chọn file, "Nghe lại mẫu", "Tên giọng") → "Dùng cho" (DongLao +
/// "Cần tải" encoder nếu thiếu) → tiến trình khi Lưu, nút chữ "Lưu" bên phải.
/// DongLao dùng tối đa **5 giây** mẫu (`max_voice_prompt_sec`): app tự chọn đoạn 5 giây
/// nhiều tiếng nhất + chuẩn hoá âm lượng (`DongLaoPromptTrim`, 1.3.1391) + báo "Đã cắt",
/// không từ chối; thu tự dừng ở 10 giây.
struct DongLaoVoiceCloneSheet: View {
    enum Source: String, CaseIterable, Identifiable {
        case record = "Thu âm"
        case file = "Chọn file"
        case tts = "TTS khác"
        var id: String { rawValue }
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @ObservedObject private var downloads = ModelDownloadCenter.shared

    /// Giọng clone vừa lưu — màn chọn giọng chọn + nạp lại danh sách.
    let onSaved: (DongLaoVoiceCatalog.Voice) -> Void

    @State private var source: Source = .record
    @State private var name = ""
    @State private var sampleURL: URL?
    @State private var sampleSeconds: Double?
    @State private var isPickingFile = false
    @State private var isSaving = false
    @State private var statusMessage = ""
    @State private var isError = false
    @State private var cutNote = ""
    @State private var recorder: VieNeuVoiceRecorder?
    @State private var isRecording = false
    @State private var recordedSeconds: Double = 0
    @State private var levelFraction: Double = 0
    @State private var samplePlayer: AVAudioPlayer?
    @State private var isPlayingSample = false
    @State private var saveTask: Task<Void, Never>?

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    /// Thu tối đa 10 giây rồi tự dừng; phần dùng là ≤5 giây cắt ở chỗ ngắt.
    private static let maxRecordSeconds = 10.0
    private var canSave: Bool {
        sampleURL != nil && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isRecording && !isSaving
    }
    private var encoderEntry: ModelDownloadCenter.Entry? { downloads.entry(id: ModelDownloadCenter.Target.dongLaoEncoder) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Nhân bản giọng") {
                Button("Lưu") { save() }
                    .headerTextButton()
                    .disabled(!canSave)
            }
            Picker("Nguồn mẫu", selection: $source) {
                ForEach(Source.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(isRecording || isSaving)
            .glassSheetCell()
            sampleSection
            targetSection
            if isSaving || !statusMessage.isEmpty {
                progressSection
            }
        }
        .glassSheetContentPadding()
        // Gắn ở gốc màn như sheet VieNeu (`.fileImporter` không trả kết quả ở LiveContainer).
        .background(
            DocumentPickerPresenter(
                isPresented: $isPickingFile,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: false,
                onPick: { urls in
                    if let url = urls.first { acceptPickedFile(url) }
                },
                onCancel: nil
            )
        )
        .onReceive(ticker) { _ in tick() }
        .onDisappear {
            saveTask?.cancel()
            if isRecording { recorder?.discard() }
            samplePlayer?.stop()
        }
    }
    // MARK: - Mẫu giọng
    private var sampleSection: some View {
        GlassSheetSection {
            if source == .record {
                recordBlock
                    .glassSheetCell()
            } else if source == .tts {
                CloneSampleSourceSection(target: .donglao, isBusy: isSaving || isRecording,
                    onSample: { url, _, label in
                        acceptSample(url: url)
                        statusMessage = "Đã tạo mẫu từ \(label)."; isError = false
                    },
                    onError: { showError($0) })
            } else {
                Button { isPickingFile = true } label: {
                    Label(sampleURL == nil ? "Chọn file âm thanh" : "Chọn file khác", systemImage: "folder")
                        .glassSheetCell()
                }
                .buttonStyle(.borderless)
                .disabled(isSaving)
            }
            Button {
                toggleSamplePlayback()
            } label: {
                HStack {
                    Label(isPlayingSample ? "Dừng nghe" : "Nghe lại mẫu",
                          systemImage: isPlayingSample ? "stop.circle" : "play.circle")
                    Spacer()
                    if let sampleSeconds {
                        Text(Self.seconds(sampleSeconds))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }
                }
                .glassSheetCell()
            }
            .buttonStyle(.borderless)
            .disabled(sampleURL == nil || isRecording || isSaving)
            if !cutNote.isEmpty {
                LabeledContent("Đã cắt", value: cutNote)
                    .monospacedDigit()
                    .glassSheetCell()
            }
            TextField("Tên giọng", text: $name)
                .textInputAutocapitalization(.words)
                .disabled(isSaving)
                .glassSheetCell()
        } header: {
            SectionHelpHeader("Mẫu giọng", paragraphs: [
                "Đọc tự nhiên ở chỗ yên tĩnh, nói liền mạch 8–10 giây, ít ngắt câu dài; bấm dừng khi xong. DongLao dùng tối đa 5 giây: app tự chọn đoạn 5 giây nhiều tiếng nhất trong mẫu, chuẩn hoá âm lượng cho giống dải giọng mẫu, và báo ở hàng \"Đã cắt\". Mẫu file dài hơn cũng được.",
                "Chỉ clone giọng anh có quyền sử dụng."
            ])
        }
    }

    /// Nút tròn lớn (mic ↔ stop), đồng hồ, thanh mức âm — như sheet VieNeu.
    private var recordBlock: some View {
        VStack(spacing: 10) {
            Button { toggleRecording() } label: {
                ZStack {
                    Circle()
                        .fill(isRecording ? Color.red.opacity(0.85) : Color.accentColor.opacity(0.18))
                    Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(isRecording ? .white : .accentColor)
                }
                .frame(width: 72, height: 72)
                .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .disabled(isSaving)
            .accessibilityLabel(isRecording ? "Dừng thu" : "Bắt đầu thu")

            Text(Self.seconds(isRecording ? recordedSeconds : (sampleSeconds ?? 0)))
                .font(.system(.subheadline, design: .monospaced))
                .foregroundColor(.secondary)
            ProgressView(value: isRecording ? levelFraction : 0)
                .progressViewStyle(.linear)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }
    // MARK: - Dùng cho
    private var targetSection: some View {
        GlassSheetSection {
            LabeledContent("Giọng clone cho", value: "DongLao")
                .glassSheetCell()
            if DongLaoVoiceEncoder.missingByteCount > 0 {
                LabeledContent(
                    "Cần tải",
                    value: VieNeuSizeFormatter.megabytes(DongLaoVoiceEncoder.missingByteCount)
                )
                .glassSheetCell()
            } else {
                Button(role: .destructive) {
                    deleteEncoderPack()
                } label: {
                    Label("Xoá gói encoder clone (~312 MB)", systemImage: "trash")
                        .glassSheetCell()
                }
                .buttonStyle(.borderless)
                .disabled(isSaving)
            }
        } header: {
            SectionHelpHeader("Dùng cho", paragraphs: [
                "Giọng clone dùng như giọng preset DongLao: chọn trong danh sách giọng, thử giọng, làm giọng dự phòng. Lần clone đầu cần tải gói encoder khoảng 312 MB; giọng đã clone không cần gói này để đọc."
            ])
        }
    }
    // MARK: - Tiến trình
    private var progressSection: some View {
        GlassSheetSection {
            if isSaving {
                HStack(spacing: 10) {
                    ProgressView()
                        .frame(width: 22)
                    Text(downloadTitle)
                        .font(.subheadline)
                        .monospacedDigit()
                }
                .glassSheetCell()
                if encoderEntry?.state.isRunning == true {
                    Button(role: .destructive) {
                        downloads.cancel(id: ModelDownloadCenter.Target.dongLaoEncoder)
                    } label: {
                        Label("Huỷ tải", systemImage: "stop.fill")
                            .glassSheetCell()
                    }
                    .buttonStyle(.borderless)
                }
            }
            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundColor(isError ? .red : .secondary)
                    .glassSheetCell()
            }
        }
    }
    private var downloadTitle: String {
        if let entry = encoderEntry, entry.state.isRunning {
            if entry.isQueued { return "Đang chờ lượt tải khác…" }
            if entry.totalBytes > 0 {
                let percent = Int(Double(entry.completedBytes) / Double(entry.totalBytes) * 100)
                return String(format: "Đang tải gói encoder %d%% · %.0f / %.0f MB",
                              percent, Double(entry.completedBytes) / 1_000_000,
                              Double(entry.totalBytes) / 1_000_000)
            }
            return "Đang tải gói encoder…"
        }
        return "Đang tạo giọng clone…"
    }
    // MARK: - Hành động
    private func tick() {
        guard isRecording else {
            if isPlayingSample, samplePlayer?.isPlaying != true { isPlayingSample = false }
            return
        }
        guard let recorder else { return }
        recordedSeconds = recorder.elapsed
        let level = recorder.refreshLevel()
        levelFraction = min(1, max(0, Double(level + 60) / 60))
        if recordedSeconds >= Self.maxRecordSeconds {
            stopRecording(autoStopped: true)
        }
    }
    private func toggleRecording() {
        if isRecording {
            stopRecording(autoStopped: false)
            return
        }
        Task { @MainActor in
            guard await VieNeuVoiceRecorder.requestPermission() else {
                showError(VieNeuVoiceRecorder.RecorderError.permissionDenied.localizedDescription)
                return
            }
            TTSManager.shared.stop()
            do {
                let recorder = VieNeuVoiceRecorder()
                try recorder.start()
                self.recorder = recorder
                isRecording = true
                recordedSeconds = 0
                statusMessage = ""
                cutNote = ""
            } catch {
                showError(error.localizedDescription)
            }
        }
    }
    private func stopRecording(autoStopped: Bool) {
        isRecording = false
        guard let url = recorder?.stop() else {
            showError(VieNeuVoiceRecorder.RecorderError.emptyRecording.localizedDescription)
            return
        }
        acceptSample(url: url)
        if autoStopped {
            statusMessage = "Đã tự dừng thu ở 10 giây; mẫu dùng tối đa 5 giây đầu cắt ở chỗ ngắt."
            isError = false
        }
    }
    private func acceptPickedFile(_ url: URL) {
        // File ngoài sandbox: chép vào tạm để đọc không cần giữ quyền truy cập.
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
        let copy = FileManager.default.temporaryDirectory
            .appendingPathComponent("donglao-sample-\(UUID().uuidString).\(url.pathExtension)")
        do {
            try FileManager.default.copyItem(at: url, to: copy)
            acceptSample(url: copy)
        } catch {
            showError("Không chép được file mẫu: \(error.localizedDescription)")
        }
    }
    private func acceptSample(url: URL) {
        sampleURL = url
        cutNote = ""
        statusMessage = ""
        if let player = try? AVAudioPlayer(contentsOf: url) {
            sampleSeconds = player.duration
            if player.duration > DongLaoPromptTrim.maxSeconds {
                cutNote = "mẫu \(Self.seconds(player.duration)) → dùng đoạn tốt nhất tối đa 5,0 s"
            }
        } else {
            sampleSeconds = nil
        }
    }
    private func toggleSamplePlayback() {
        if isPlayingSample {
            samplePlayer?.stop()
            isPlayingSample = false
            return
        }
        guard let sampleURL, let player = try? AVAudioPlayer(contentsOf: sampleURL) else { return }
        samplePlayer = player
        player.play()
        isPlayingSample = true
    }
    private func save() {
        guard canSave, let sampleURL else { return }
        isSaving = true
        statusMessage = ""
        isError = false
        let voiceName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        saveTask = Task { @MainActor in
            do {
                if !DongLaoVoiceEncoder.isInstalled {
                    downloads.startDongLaoEncoder()
                    let state = await downloads.waitForJob(id: ModelDownloadCenter.Target.dongLaoEncoder)
                    if case .failed(let message) = state {
                        throw DongLaoVoiceEncoder.Failure.sampleUnreadable("tải encoder lỗi: \(message)")
                    }
                    guard DongLaoVoiceEncoder.isInstalled else { throw CancellationError() }
                }
                let encoded = try await Task.detached(priority: .userInitiated) {
                    try DongLaoVoiceEncoder.encode(sampleURL: sampleURL)
                }.value
                let record = try DongLaoClonedVoiceStore.save(
                    name: voiceName, embedding: encoded.embedding
                )
                isSaving = false
                if encoded.wasTrimmed {
                    cutNote = "\(Self.seconds(encoded.originalSeconds)) → \(Self.seconds(encoded.keptSeconds))"
                }
                let cutText = encoded.wasTrimmed
                    ? "Đã chọn đoạn tốt nhất \(Self.seconds(encoded.keptSeconds)) từ mẫu \(Self.seconds(encoded.originalSeconds)) và tạo"
                    : "Đã tạo"
                ToastManager.shared.show(
                    message: "\(cutText) giọng clone \(voiceName)." + (encoded.warning.map { " \($0)" } ?? ""),
                    type: encoded.warning == nil ? .success : .info)
                if let voice = DongLaoVoiceCatalog.voice(id: record.id) {
                    onSaved(voice)
                }
                close()
            } catch is CancellationError {
                isSaving = false
                statusMessage = "Đã huỷ."
                isError = false
            } catch {
                isSaving = false
                showError(error.localizedDescription)
            }
        }
    }
    private func deleteEncoderPack() {
        do {
            try DongLaoVoiceEncoder.deletePack()
            statusMessage = "Đã xoá gói encoder; giọng clone đã tạo vẫn đọc được."
            isError = false
        } catch {
            showError("Lỗi xoá gói encoder: \(error.localizedDescription)")
        }
    }
    private func showError(_ message: String) { statusMessage = message; isError = true }
    private func close() { if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() } }
    private static func seconds(_ value: Double) -> String {
        String(format: "%.1f s", value).replacingOccurrences(of: ".", with: ",")
    }
}
