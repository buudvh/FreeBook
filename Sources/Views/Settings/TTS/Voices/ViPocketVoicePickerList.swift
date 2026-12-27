import SwiftUI

/// Danh sách giọng của sheet chọn giọng **ViPocket Việt–Anh** — hai giọng v2 Ngọc Huyền /
/// Thiền Tâm Đức trong một model, hàng dùng chung `TTSVoiceListRow` như NghiTTS / vtts / Siri
/// (nút tròn 36 pt bên trái, badge Nhẹ, ✓ giọng đang chọn, 🗑 cuối hàng khi đã tải, hàng kính
/// `glassSheetRows`, ô tìm lọc theo tên).
///
/// - Chưa tải ⇒ ⬇ tải model v2 fp16 (~44,7 MB + `sea_g2p.bin` dùng chung với VieNeu nếu máy chưa có)
///   qua `ModelDownloadCenter`; thân hàng mờ, không chọn được.
/// - Đang tải ⇒ ■ kèm tiến độ theo byte trên hàng, bấm = huỷ tải.
/// - Đã tải ⇒ chạm hàng chọn giọng (`selectViPocketVoice`, khuôn DongLao), ▶ thử giọng
///   (`TTSVoicePreviewPlayer`, bấm nữa = dừng), dòng phụ dung lượng, 🗑 cuối hàng + nhấn giữ
///   "Xoá giọng" theo chuẩn chung (hỏi lại; xoá cả model hai giọng, không xoá `sea_g2p.bin`
///   vì VieNeu dùng chung); đang tải / chưa tải khoá kèm lý do.
struct ViPocketVoicePickerList: View {
    /// Chữ ô tìm (chưa chuẩn hoá).
    let query: String
    /// Có ⇒ chọn vào đây (nguồn mẫu nhân bản, thuyết minh phim), không đụng giọng của trình đọc.
    var source: TTSSourceVoiceSelection? = nil

    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @State private var isInstalled = ViPocketModelStore.isInstalled
    @State private var selectedID = ViPocketModelStore.storedVoice.id
    @State private var showingDeleteConfirmation = false

    private var entry: ModelDownloadCenter.Entry? {
        downloads.entry(id: ModelDownloadCenter.Target.viPocketModel)
    }

    private func previewKey(_ voice: ViPocketModelStore.Voice) -> String {
        "vipocket:\(voice.id)"
    }

    var body: some View {
        let normalized = VoiceNameSearch.normalize(query)
        let visible = ViPocketModelStore.voices.filter {
            VoiceNameSearch.matches($0.name, normalizedQuery: normalized)
        }
        List {
            Group {
                if visible.isEmpty {
                    TTSVoiceNoMatchSection(query: query)
                } else {
                    Section("Giọng trên máy") {
                        ForEach(visible) { voice in
                            row(voice)
                        }
                    }
                }
            }
            .glassSheetRows()
        }
        .onAppear {
            isInstalled = ViPocketModelStore.isInstalled
            selectedID = ViPocketModelStore.storedVoice.id
        }
        .onDisappear { TTSVoicePreviewPlayer.shared.finishSession() }
        .onChange(of: downloads.isBusy) { _, _ in
            isInstalled = ViPocketModelStore.isInstalled
        }
        .ttsVoiceDeleteConfirmation(
            name: "ViPocket",
            isPresented: $showingDeleteConfirmation,
            message: "Xoá file model ViPocket (44,7 MB, cả hai giọng) khỏi máy. Bộ phiên âm dùng chung với "
                + "VieNeu vẫn giữ; tải lại bằng nút ⬇ của giọng.",
            onDelete: { commitDeletion() }
        )
    }

    // MARK: - Hàng

    @ViewBuilder
    private func row(_ voice: ViPocketModelStore.Voice) -> some View {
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
        _ voice: ViPocketModelStore.Voice, isDownloading: Bool
    ) -> TTSVoiceListRow.Primary {
        if isDownloading { return .downloading }
        guard isInstalled else { return .download }
        return TTSVoicePreviewPlayer.shared.isActive(previewKey(voice)) ? .stop : .play
    }

    private func detailText(_ voice: ViPocketModelStore.Voice) -> String {
        if let entry, case .failed(let message) = entry.state, !isInstalled {
            return "Tải lỗi: \(message)"
        }
        if isInstalled { return "\(voice.detail) · 44,7 MB · 24 kHz" }
        let missingMB = Double(ViPocketModelStore.missingByteCount) / 1_048_576
        return String(format: "chưa tải · cần tải khoảng %.1f MB", missingMB)
    }

    /// Tiến độ theo byte như hàng NghiTTS: "Đang tải 37% · 8 / 20 MB"; đang xếp hàng thì nói rõ.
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

    /// Nút tròn: đang tải ⇒ huỷ tải; chưa tải ⇒ tải; đã tải ⇒ thử / dừng thử giọng.
    private func primaryTapped(_ voice: ViPocketModelStore.Voice, isDownloading: Bool) {
        if isDownloading {
            downloads.cancel(id: ModelDownloadCenter.Target.viPocketModel)
            return
        }
        guard isInstalled else {
            downloads.startViPocketModel()
            return
        }
        TTSVoicePreviewToggle.toggle(
            key: previewKey(voice), request: .vipocket(voiceId: voice.id)
        )
    }

    private func select(_ voice: ViPocketModelStore.Voice) {
        guard isInstalled else { return }
        if let source {
            source.select(optionId: previewKey(voice))
            return
        }
        guard selectedID != voice.id else { return }
        selectedID = voice.id
        TTSManager.shared.selectViPocketVoice(voice)
    }

    private func commitDeletion() {
        TTSVoicePreviewPlayer.shared.stop()
        // Đang đọc bằng ViPocket (trình đọc chính hoặc giọng dự phòng của trình đọc online) thì dừng
        // phiên trước: xoá model dưới chân phiên đang chạy là đoạn kế lỗi từng đoạn. Xoá xong bỏ
        // tiếng đệm đã tổng hợp — không phát lại tiếng của model vừa xoá.
        let tts = TTSManager.shared
        let usesViPocket = tts.tool == ViPocketModelStore.tool
            || TTSOnlineFallbackSettings.engine == .vipocket
        if usesViPocket, tts.isPlaying || tts.showFloatingWidget {
            tts.stop()
        }
        Task { @MainActor in
            // Chờ session nhả xong mới xoá file (nhả ngoài main, không đứng UI).
            await ViPocketTTSService.shared.releaseRuntimeAndWait()
            do {
                try ViPocketModelStore.deleteModel()
                isInstalled = ViPocketModelStore.isInstalled
                TTSManager.shared.clearPrefetchCache()
                TTSVoiceDeleteButton.toastDeleted("ViPocket")
            } catch {
                TTSVoiceDeleteButton.toastDeleteFailed("ViPocket", error)
            }
        }
    }
}
