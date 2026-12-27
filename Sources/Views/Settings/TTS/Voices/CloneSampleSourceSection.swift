import SwiftUI

/// Khối **"Tạo từ giọng TTS khác"** trong sheet nhân bản giọng (VieNeu Nano/Turbo, DongLao — 1.3.1394):
/// chọn giọng nguồn bằng đúng hai hàng của Cài đặt TTS (`TTSSourceVoiceRows`), sửa đoạn văn mẫu
/// (mặc định theo trình đích, lưu lần sửa cuối), bấm tạo ⇒ `CloneSampleSynthesizer` tổng hợp thành
/// file mẫu và trả về sheet qua `onSample` để nghe lại + lưu clone như file chọn tay. Giọng chưa tải
/// thì tải ở sheet chọn giọng; trình online nạp danh sách giọng ngay khi được chọn.
struct CloneSampleSourceSection: View {
    let target: CloneSampleSynthesizer.Target
    /// Sheet đang lưu clone / thu âm ⇒ khoá khối này.
    let isBusy: Bool
    /// Giọng nguồn đang chọn đổi (nạp danh sách / đổi trình / đổi giọng) — sheet tự điền tên
    /// clone từ `voiceName` khi `isNameResolved` (ext chưa nạp danh sách thì không điền tên giả).
    let onSelectionChange: (CloneSampleSynthesizer.Option?) -> Void
    let onSample: (CloneSampleSynthesizer.Result) -> Void
    let onError: (String) -> Void

    @State private var selection = TTSSourceVoiceSelection(allowsOnline: true)
    @State private var text = ""
    @State private var isCreating = false
    @State private var createdLabel = ""
    @State private var createTask: Task<Void, Never>?
    /// Khoá lựa chọn đã báo lần cuối — nạp lại danh sách mà lựa chọn không đổi thì không báo
    /// lại (tránh tự điền lại tên anh vừa xoá trắng).
    @State private var lastNotifiedKey = "\u{0}"

    private var selected: CloneSampleSynthesizer.Option? { selection.selected }

    private var words: Int { CloneSampleSynthesizer.wordCount(text) }
    private var estimated: Double { CloneSampleSynthesizer.estimatedSeconds(text) }
    private var isTooShort: Bool {
        words < target.minimumWords || estimated < target.minimumSeconds
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TTSSourceVoiceRows(selection: selection, usesSheetCells: true, segmentKey: "ttsReaderPickerSegment.clone")
                .disabled(isCreating || isBusy)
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
        .onAppear {
            if text.isEmpty { text = target.text }
        }
        .onChange(of: selection.selected, initial: true) { _, _ in notifySelectionChange() }
        .onChange(of: target) { _, newTarget in
            text = newTarget.text
        }
        .onChange(of: text) { _, newText in
            target.saveText(newText)
        }
        .onDisappear {
            createTask?.cancel()
            // Danh sách giọng tiện ích chỉ giữ một tiện ích: vừa mượn cho giọng nguồn thì trả lại cho trình đọc.
            let reader = TTSManager.shared.tool
            if TTSManager.isExtensionTool(reader), ExtensionTTSVoiceList.shared.packageId != reader {
                ExtensionTTSVoiceList.shared.load(packageId: reader)
            }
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
