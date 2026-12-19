import Combine
import SwiftUI

/// **Sheet "Nhân bản giọng"** (1.3.901, mockup anh Bửu duyệt) — mở từ hàng "Nhân bản giọng đọc" của sheet chọn giọng.
///
/// Segmented "Thu âm" | "Chọn file" → section "Mẫu giọng" (khối thu / chọn file, "Nghe lại mẫu", "Tên giọng") → section
/// "Dùng cho" (chip Nano | Turbo | Cả hai, "Khử nhiễu mẫu", số liệu "Cần tải") → tiến trình từng bước khi Lưu.
/// Giải thích chỉ nằm sau nút "?" của hai section. Nút chữ "Lưu" bên phải; vuốt xuống đóng thẳng (không hỏi "Bỏ thay đổi?" từ
/// 1.3.1214; dọn ở `onDisappear`); đóng lúc đang lưu ⇒ huỷ lượt lưu (chỉ các lượt tải nó khởi tạo), mẫu tạm xoá sau khi lượt dở dừng
/// hẳn (`VieNeuVoiceCloneFlow.cleanUp`). Logic ở `VieNeuVoiceCloneFlow`. **Sheet đo trước** (1.3.1199,
/// `.glassPremeasuredSheet`): thân là `VStack` các ô; lúc Lưu khối tiến trình hiện thêm ⇒ sheet giãn mượt.
struct VieNeuVoiceCloneSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @State private var flow: VieNeuVoiceCloneFlow
    @State private var isPickingFile = false

    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    init(target: VieNeuVoiceCloneFlow.Target) {
        _flow = State(initialValue: VieNeuVoiceCloneFlow(target: target))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Nhân bản giọng") {
                Button("Lưu") { flow.save() }
                    .headerTextButton()
                    .disabled(!flow.canSave)
            }
            Picker("Nguồn mẫu", selection: Bindable(flow).source) {
                ForEach(VieNeuVoiceCloneFlow.Source.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(flow.isRecording || flow.isSaving)
            .glassSheetCell()
            sampleSection
            targetSection
            if flow.isSaving || !flow.completedSteps.isEmpty || !flow.statusMessage.isEmpty || showsBlockReason {
                progressSection
            }
        }
        .glassSheetContentPadding()
        // Gắn ở gốc màn (cách đã chạy được trong LiveContainer); `.fileImporter` không trả kết quả ở đó.
        .background(
            DocumentPickerPresenter(
                isPresented: $isPickingFile,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: false,
                onPick: { urls in
                    if let url = urls.first { flow.acceptPickedFile(url) }
                },
                onCancel: nil
            )
        )
        // Vuốt xuống đóng thẳng (1.3.1214, không hỏi "Bỏ thay đổi?"); `onDisappear` huỷ lượt lưu dở + xoá mẫu tạm.
        .onAppear { flow.refreshMissingBytes() }
        .onReceive(ticker) { _ in flow.tick() }
        .onChange(of: flow.source) { _, _ in flow.sourceChanged() }
        .onChange(of: flow.target) { _, _ in flow.targetChanged() }
        .onChange(of: flow.finishToken) { _, _ in close() }
        .onDisappear { flow.cleanUp() }
    }

    /// Sheet đo trước ⇒ nơi trình bày đóng (có `onDismiss`); đường `.sheet` cũ ⇒ `dismiss()` của SwiftUI.
    private func close() {
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }

    // MARK: - Mẫu giọng

    private var sampleSection: some View {
        GlassSheetSection {
            if flow.source == .record {
                recordBlock
                    .glassSheetCell()
            } else if flow.source == .tts {
                CloneSampleSourceSection(
                    target: flow.target == .nano ? .nano : (flow.target == .turbo ? .turbo : .both),
                    isBusy: flow.isSaving || flow.isRecording,
                    onSelectionChange: { flow.sourceSelectionChanged($0) },
                    onSample: { flow.acceptSynthesizedSample($0) },
                    onError: { flow.showError($0) }
                )
            } else {
                Button {
                    isPickingFile = true
                } label: {
                    Label(flow.sampleURL == nil ? "Chọn file âm thanh" : "Chọn file khác", systemImage: "folder")
                        .glassSheetCell()
                }
                .buttonStyle(.borderless)
                .disabled(flow.isSaving || flow.isProbing)
                if flow.isProbing {
                    ProgressView()
                        .glassSheetCell()
                }
            }
            Button {
                flow.toggleSamplePlayback()
            } label: {
                HStack {
                    Label(flow.isPlayingSample ? "Dừng nghe" : "Nghe lại mẫu", systemImage: flow.isPlayingSample ? "stop.circle" : "play.circle")
                    Spacer()
                    if let seconds = flow.sampleSeconds {
                        Text(Self.seconds(seconds))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }
                }
                .glassSheetCell()
            }
            .buttonStyle(.borderless)
            .disabled(flow.sampleURL == nil || flow.isRecording || flow.isSaving)
            if let original = flow.originalSampleSeconds, let kept = flow.sampleSeconds {
                LabeledContent("Đã cắt", value: "\(Self.number(kept)) / \(Self.seconds(original))")
                    .monospacedDigit()
                    .glassSheetCell()
            }
            TextField("Tên giọng", text: Bindable(flow).name)
                .textInputAutocapitalization(.words)
                .disabled(flow.isSaving)
                .glassSheetCell()
        } header: {
            SectionHelpHeader("Mẫu giọng", paragraphs: [
                "Đọc tự nhiên ở chỗ yên tĩnh, 5–15 giây là đủ; bấm dừng khi xong. Mẫu dài bao nhiêu cũng được. Nguồn \"TTS khác\": tạo mẫu từ một giọng đọc khác (ext online, Siri, hoặc trình offline đã tải) bằng đoạn văn sửa được.",
                "Giọng Nano dùng tối đa 30 giây đầu: mẫu dài hơn thì app tự cắt ở chỗ ngắt hơi gần giây 29,5 (hàng \"Đã cắt\"). Giọng Turbo dùng khoảng 8 giây tiếng nói đầu (đã bỏ khoảng lặng), cũng cắt ở chỗ ngắt hơi."
            ])
        }
    }

    /// Nút tròn lớn (mic ↔ stop), đồng hồ "5,2 s" (không giới hạn — người dùng tự dừng), thanh mức âm.
    private var recordBlock: some View {
        VStack(spacing: 10) {
            Button {
                flow.toggleRecording()
            } label: {
                ZStack {
                    Circle()
                        .fill(flow.isRecording ? Color.red.opacity(0.85) : Color.accentColor.opacity(0.18))
                    Image(systemName: flow.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(flow.isRecording ? .white : .accentColor)
                }
                .frame(width: 72, height: 72)
                .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .disabled(flow.isSaving || flow.isProbing)
            .accessibilityLabel(flow.isRecording ? "Dừng thu" : "Bắt đầu thu")

            Text(Self.seconds(flow.isRecording ? flow.recordedSeconds : (flow.sampleSeconds ?? 0)))
                .font(.system(.subheadline, design: .monospaced))
                .foregroundColor(.secondary)
            ProgressView(value: flow.isRecording ? flow.levelFraction : 0)
                .progressViewStyle(.linear)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    // MARK: - Dùng cho

    private var targetSection: some View {
        GlassSheetSection {
            VieNeuChipBar(
                options: [
                    (value: VieNeuVoiceCloneFlow.Target.nano, title: "Nano"),
                    (value: .turbo, title: "Turbo"),
                    (value: .both, title: "Cả hai")
                ],
                selection: Bindable(flow).target
            )
            .disabled(flow.isSaving)
            .glassSheetCell()
            Toggle("Khử nhiễu mẫu", isOn: Bindable(flow).denoise)
                .disabled(flow.isSaving)
                .glassSheetCell()
            if flow.missingBytes > 0 {
                LabeledContent("Cần tải", value: VieNeuSizeFormatter.megabytes(flow.missingBytes))
                    .glassSheetCell()
            }
        } header: {
            SectionHelpHeader("Dùng cho", paragraphs: [
                "Cả hai: app tạo một giọng Nano và một giọng Turbo từ cùng mẫu. Mẫu được cắt khoảng lặng hai đầu và khử nhiễu (mặc định bật) trước khi nhân bản cho cả Nano lẫn Turbo. Thiếu gói nào thì Lưu sẽ tải gói đó trước."
            ])
        }
    }

    // MARK: - Tiến trình

    private var progressSection: some View {
        GlassSheetSection {
            if flow.isSaving || !flow.completedSteps.isEmpty {
                if flow.downloadTotal > 0 || flow.completedSteps.contains(.downloading) {
                    stepRow(.downloading, title: downloadTitle)
                        .glassSheetCell()
                }
                if flow.target.includesNano {
                    stepRow(.nano, title: flow.step == .nano ? (VieNeuCloneStageText.nano(flow.nanoStage) ?? "Đang tạo giọng Nano…") : "Giọng Nano")
                        .glassSheetCell()
                }
                if flow.target.includesTurbo {
                    stepRow(.turbo, title: flow.step == .turbo ? VieNeuCloneStageText.turbo(VieNeuTurboVoiceCloneCoordinator.shared.stage) : "Giọng Turbo")
                        .glassSheetCell()
                }
            }
            if flow.isSaving, flow.step == .downloading {
                Button(role: .destructive) {
                    flow.cancelSave()
                } label: {
                    Label("Huỷ tải", systemImage: "stop.fill")
                        .glassSheetCell()
                }
                .buttonStyle(.borderless)
            }
            if !flow.statusMessage.isEmpty {
                Text(flow.statusMessage)
                    .font(.footnote)
                    .foregroundColor(flow.isError ? .red : .secondary)
                    .glassSheetCell()
            } else if showsBlockReason, let reason = flow.saveBlockReason {
                Text(reason)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .glassSheetCell()
            }
        }
    }

    /// Dòng "vì sao chưa Lưu được" chỉ hiện khi đã có mẫu (vd mẫu quá dài cho Nano, chưa đặt tên) — chưa có mẫu thì nút
    /// Lưu xám là đủ hiểu.
    private var showsBlockReason: Bool {
        !flow.isSaving && flow.sampleURL != nil && flow.saveBlockReason != nil
    }

    private var downloadTitle: String {
        guard flow.step == .downloading, flow.downloadTotal > 0 else { return "Tải gói còn thiếu" }
        let done = min(flow.downloadTotal, VieNeuClonePackages.completedBytes(targets: flow.downloadTargets, in: downloads.entries))
        let percent = Int(Double(done) / Double(flow.downloadTotal) * 100)
        return String(format: "Đang tải gói %d%% · %.0f / %.0f MB", percent, Double(done) / 1_000_000, Double(flow.downloadTotal) / 1_000_000)
    }

    private func stepRow(_ step: VieNeuVoiceCloneFlow.Step, title: String) -> some View {
        HStack(spacing: 10) {
            Group {
                if flow.completedSteps.contains(step) {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                } else if flow.step == step {
                    ProgressView()
                } else {
                    Image(systemName: "circle").foregroundColor(.secondary)
                }
            }
            .frame(width: 22)
            Text(title)
                .font(.subheadline)
                .foregroundColor(flow.step == step ? .primary : .secondary)
                .monospacedDigit()
        }
    }

    /// "5,2 s" — dấu phẩy thập phân như mockup.
    static func seconds(_ value: Double) -> String {
        number(value) + " s"
    }

    /// "29,3" — số giây không đơn vị (hàng "Đã cắt": "29,3 / 45,2 s").
    static func number(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
    }
}
