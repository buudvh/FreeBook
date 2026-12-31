import SwiftUI

/// Danh sách giọng của sheet chọn giọng **VietTiny Việt–Anh** — 24 giọng preset trong một
/// bundle zip tải một lần (~7,0 MB), nhóm theo miền Bắc / Trung / Nam (miền nằm trong
/// `detail` của giọng, vd "Nữ · Bắc"), hàng dùng chung `TTSVoiceListRow` như ViPocket
/// (nút tròn 36 pt bên trái, badge Nhẹ, ✓ giọng đang chọn, 🗑 cuối hàng khi đã tải, hàng
/// kính `glassSheetRows`, ô tìm lọc theo tên). Không clone / thêm giọng.
///
/// - Chưa tải ⇒ ⬇ tải cả bundle qua `ModelDownloadCenter`; thân hàng mờ, không chọn được.
/// - Đang tải ⇒ ■ kèm tiến độ theo byte trên hàng, bấm = huỷ tải.
/// - Đã tải ⇒ chạm hàng chọn giọng (`selectVietTinyVoice`, khuôn ViPocket), ▶ thử giọng
///   (`TTSVoicePreviewPlayer`, bấm nữa = dừng), 🗑 cuối hàng + nhấn giữ "Xoá giọng" theo
///   chuẩn chung (hỏi lại; xoá cả bundle 24 giọng); đang tải / chưa tải khoá kèm lý do.
struct VietTinyVoicePickerList: View {
    /// Chữ ô tìm (chưa chuẩn hoá).
    let query: String
    /// Có ⇒ chọn vào đây (nguồn mẫu nhân bản, thuyết minh phim), không đụng giọng của trình đọc.
    var source: TTSSourceVoiceSelection? = nil

    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @State private var isInstalled = VietTinyModelStore.isInstalled
    @State private var selectedID = VietTinyModelStore.storedVoice.id
    @State private var showingDeleteConfirmation = false

    /// Thứ tự miền hiện trong danh sách; giọng lạ miền (catalog đổi) rơi vào mục cuối.
    private static let regions = ["Bắc", "Trung", "Nam"]

    private var entry: ModelDownloadCenter.Entry? {
        downloads.entry(id: ModelDownloadCenter.Target.vietTinyModel)
    }

    private func previewKey(_ voice: VietTinyModelStore.Voice) -> String {
        "viettiny:\(voice.id)"
    }

    /// Miền của giọng từ `detail` ("Nữ · Bắc" ⇒ "Bắc").
    private static func region(of voice: VietTinyModelStore.Voice) -> String {
        voice.detail.components(separatedBy: "·").last?
            .trimmingCharacters(in: .whitespaces) ?? ""
    }

    var body: some View {
        let normalized = VoiceNameSearch.normalize(query)
        let visible = VietTinyModelStore.voices.filter {
            VoiceNameSearch.matches($0.name, normalizedQuery: normalized)
        }
        List {
            Group {
                if visible.isEmpty {
                    TTSVoiceNoMatchSection(query: query)
                } else {
                    ForEach(Self.regions, id: \.self) { region in
                        let voices = visible.filter { Self.region(of: $0) == region }
                        if !voices.isEmpty {
                            Section("Giọng miền \(region)") {
                                ForEach(voices) { voice in
                                    row(voice)
                                }
                            }
                        }
                    }
                    let other = visible.filter { !Self.regions.contains(Self.region(of: $0)) }
                    if !other.isEmpty {
                        Section("Giọng trên máy") {
                            ForEach(other) { voice in
                                row(voice)
                            }
                        }
                    }
                }
            }
            .glassSheetRows()
        }
        .onAppear {
            isInstalled = VietTinyModelStore.isInstalled
            selectedID = VietTinyModelStore.storedVoice.id
        }
        .onDisappear { TTSVoicePreviewPlayer.shared.finishSession() }
        .onChange(of: downloads.isBusy) { _, _ in
            isInstalled = VietTinyModelStore.isInstalled
        }
        .ttsVoiceDeleteConfirmation(
            name: "VietTiny",
            isPresented: $showingDeleteConfirmation,
            message: "Xoá bundle VietTiny (cả 24 giọng, khoảng 7,8 MB sau giải nén) khỏi máy. "
                + "Tải lại bằng nút ⬇ của giọng.",
            onDelete: { commitDeletion() }
        )
    }

    // MARK: - Hàng

    @ViewBuilder
    private func row(_ voice: VietTinyModelStore.Voice) -> some View {
        let isDownloading = entry?.state.isRunning ?? false
        let deleteState: TTSVoiceDeleteButton.State = isDownloading
            ? .locked(reason: "đang tải")
            : (isInstalled
                ? .enabled { showingDeleteConfirmation = true }
                : .locked(reason: "chưa tải giọng này"))
        TTSVoiceListRow(
            name: voice.name,
            detail: detailText(voice),
            progress: isDownloading ? entry.map { Self.progress(of: $0) } : nil,
            isReady: isInstalled,
            isSelected: source.map { $0.optionId == previewKey(voice) } ?? (selectedID == voice.id),
            primary: primary(voice, isDownloading: isDownloading),
            badge: .light,
            onPrimary: { primaryTapped(voice, isDownloading: isDownloading) },
            onSelect: { select(voice) },
            deleteState: deleteState
        )
        .contextMenu { TTSVoiceDeleteButton.MenuItem(state: deleteState) }
    }

    private func primary(
        _ voice: VietTinyModelStore.Voice, isDownloading: Bool
    ) -> TTSVoiceListRow.Primary {
        if isDownloading { return .downloading }
        guard isInstalled else { return .download }
        return TTSVoicePreviewPlayer.shared.isActive(previewKey(voice)) ? .stop : .play
    }

    private func detailText(_ voice: VietTinyModelStore.Voice) -> String {
        if let entry, case .failed(let message) = entry.state, !isInstalled {
            return "Tải lỗi: \(message)"
        }
        if isInstalled { return "\(voice.detail) · Việt + Anh · 24 kHz" }
        let missingMB = Double(VietTinyModelStore.missingByteCount) / 1_048_576
        return String(format: "chưa tải · cần tải khoảng %.1f MB (cả 24 giọng)", missingMB)
    }

    /// Tiến độ theo byte như hàng ViPocket: "Đang tải 37% · 8 / 20 MB"; đang xếp hàng thì nói rõ.
    private static func progress(of entry: ModelDownloadCenter.Entry) -> TTSVoiceListRow.Progress {
        if entry.isQueued {
            return TTSVoiceListRow.Progress(text: "Đang chờ lượt tải khác…", fraction: nil)
        }
        if entry.totalBytes > 0 {
            return TTSVoiceListRow.Progress(text: VieNeuSizeFormatter.progress(entry), fraction: entry.fraction)
        }
        return TTSVoiceListRow.Progress(text: "Đang tải…", fraction: entry.fraction)
    }

    // MARK: - Hành động

    /// Nút tròn: đang tải ⇒ huỷ tải; chưa tải ⇒ tải bundle; đã tải ⇒ thử / dừng thử giọng.
    private func primaryTapped(_ voice: VietTinyModelStore.Voice, isDownloading: Bool) {
        if isDownloading {
            downloads.cancel(id: ModelDownloadCenter.Target.vietTinyModel)
            return
        }
        guard isInstalled else {
            downloads.startVietTinyModel()
            return
        }
        TTSVoicePreviewToggle.toggle(
            key: previewKey(voice), request: .viettiny(voiceId: voice.id)
        )
    }

    private func select(_ voice: VietTinyModelStore.Voice) {
        guard isInstalled else { return }
        if let source {
            source.select(optionId: previewKey(voice))
            return
        }
        guard selectedID != voice.id else { return }
        selectedID = voice.id
        TTSManager.shared.selectVietTinyVoice(voice)
    }

    private func commitDeletion() {
        TTSVoicePreviewPlayer.shared.stop()
        // Đang đọc bằng VietTiny (trình đọc chính hoặc giọng dự phòng của trình đọc online) thì dừng
        // phiên trước: xoá bundle dưới chân phiên đang chạy là đoạn kế lỗi từng đoạn. Xoá xong bỏ
        // tiếng đệm đã tổng hợp — không phát lại tiếng của bundle vừa xoá.
        let tts = TTSManager.shared
        let usesVietTiny = tts.tool == VietTinyModelStore.tool
            || TTSOnlineFallbackSettings.engine == .viettiny
        if usesVietTiny, tts.isPlaying || tts.showFloatingWidget {
            tts.stop()
        }
        Task { @MainActor in
            // Chờ session nhả xong mới xoá file (nhả ngoài main, không đứng UI).
            await VietTinyTTSService.shared.releaseRuntimeAndWait()
            do {
                try VietTinyModelStore.deleteModel()
                isInstalled = VietTinyModelStore.isInstalled
                TTSManager.shared.clearPrefetchCache()
                TTSVoiceDeleteButton.toastDeleted("VietTiny")
            } catch {
                TTSVoiceDeleteButton.toastDeleteFailed("VietTiny", error)
            }
        }
    }
}
