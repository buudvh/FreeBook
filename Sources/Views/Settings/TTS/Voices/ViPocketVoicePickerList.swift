import SwiftUI

/// Danh sách giọng của sheet chọn giọng **ViPocket Việt–Anh** — một giọng cố định duy nhất, hàng
/// dùng chung `TTSVoiceListRow` như NghiTTS / vtts / Siri (nút tròn 36 pt bên trái, badge Nhẹ,
/// ✓ giọng đang chọn, 🗑 cuối hàng khi đã tải, hàng kính `glassSheetRows`, ô tìm lọc theo tên).
///
/// - Chưa tải ⇒ ⬇ tải model fp32 (~40,0 MB + `sea_g2p.bin` dùng chung với VieNeu nếu máy chưa có)
///   qua `ModelDownloadCenter`; thân hàng mờ, không chọn được.
/// - Đang tải ⇒ ■ kèm tiến độ theo byte trên hàng, bấm = huỷ tải.
/// - Đã tải ⇒ ▶ thử giọng (`TTSVoicePreviewPlayer`, bấm nữa = dừng), dòng phụ dung lượng, 🗑 cuối hàng + nhấn giữ
///   "Xoá giọng" theo chuẩn chung (hỏi lại; không xoá `sea_g2p.bin` vì VieNeu dùng chung); đang tải / chưa tải khoá kèm lý do.
struct ViPocketVoicePickerList: View {
    /// Chữ ô tìm (chưa chuẩn hoá).
    let query: String
    /// `true` ⇒ nhúng trong sheet Giọng đọc offline gom (1.3.1397): không `List` riêng,
    /// không mục không khớp (sheet gom lo), tiêu đề mục có tiền tố "ViPocket", ✓ chỉ
    /// khi trình đọc là ViPocket, chạm hàng đã tải = đổi trình đọc sang ViPocket.
    var isEmbedded = false

    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @ObservedObject private var ttsManager = TTSManager.shared
    @State private var isInstalled = ViPocketModelStore.isInstalled
    @State private var showingDeleteConfirmation = false

    private var entry: ModelDownloadCenter.Entry? {
        downloads.entry(id: ModelDownloadCenter.Target.viPocketModel)
    }

    private var previewKey: String { "vipocket:\(ViPocketModelStore.voiceID)" }

    var body: some View {
        Group {
            if isEmbedded {
                sections
            } else {
                List {
                    Group { sections }
                        .glassSheetRows()
                }
            }
        }
        .onAppear { isInstalled = ViPocketModelStore.isInstalled }
        .onDisappear { if !isEmbedded { TTSVoicePreviewPlayer.shared.finishSession() } }
        .onChange(of: downloads.isBusy) { _, _ in
            isInstalled = ViPocketModelStore.isInstalled
        }
        .ttsVoiceDeleteConfirmation(
            name: ViPocketModelStore.voiceName,
            isPresented: $showingDeleteConfirmation,
            message: "Xoá file model ViPocket (40,0 MB) khỏi máy. Bộ phiên âm dùng chung với "
                + "VieNeu vẫn giữ; tải lại bằng nút ⬇ của giọng.",
            onDelete: { commitDeletion() }
        )
    }

    /// Mục giọng — thân của `List` riêng (sheet ViPocket) hoặc nhúng thẳng vào
    /// `List` của sheet gom.
    @ViewBuilder
    private var sections: some View {
        let normalized = VoiceNameSearch.normalize(query)
        let matches = VoiceNameSearch.matches(ViPocketModelStore.voiceName, normalizedQuery: normalized)
        if matches {
            Section {
                row
            } header: { Text(isEmbedded ? "ViPocket · Giọng trên máy" : "Giọng trên máy") }
        } else if !isEmbedded {
            TTSVoiceNoMatchSection(query: query)
        }
    }

    // MARK: - Hàng

    @ViewBuilder
    private var row: some View {
        let isDownloading = entry?.state.isRunning ?? false
        let deleteState: TTSVoiceDeleteButton.State = isDownloading
            ? .locked(reason: "đang tải")
            : (isInstalled
                ? .enabled { showingDeleteConfirmation = true }
                : .locked(reason: "chưa tải giọng này"))
        TTSVoiceListRow(
            name: ViPocketModelStore.voiceName,
            detail: detailText,
            progress: isDownloading ? entry.map { Self.progress(of: $0) } : nil,
            isReady: isInstalled,
            isSelected: !isEmbedded || ttsManager.tool == ViPocketModelStore.tool,
            primary: primary(isDownloading: isDownloading),
            badge: .light,
            onPrimary: { primaryTapped(isDownloading: isDownloading) },
            onSelect: { select() },
            deleteState: deleteState
        )
        .contextMenu { TTSVoiceDeleteButton.MenuItem(state: deleteState) }
    }

    private func primary(isDownloading: Bool) -> TTSVoiceListRow.Primary {
        if isDownloading { return .downloading }
        guard isInstalled else { return .download }
        return TTSVoicePreviewPlayer.shared.isActive(previewKey) ? .stop : .play
    }

    private var detailText: String {
        if let entry, case .failed(let message) = entry.state, !isInstalled {
            return "Tải lỗi: \(message)"
        }
        if isInstalled { return "40,0 MB · Việt + Anh · 24 kHz" }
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

    /// Chạm hàng: sheet riêng không làm gì (trình đọc đã là ViPocket / giọng dự phòng);
    /// sheet gom thì đổi trình đọc sang ViPocket khi model đã tải.
    private func select() {
        guard isEmbedded, isInstalled, ttsManager.tool != ViPocketModelStore.tool else { return }
        ttsManager.selectOfflineVoice(tool: ViPocketModelStore.tool) {}
    }

    /// Nút tròn: đang tải ⇒ huỷ tải; chưa tải ⇒ tải; đã tải ⇒ thử / dừng thử giọng.
    private func primaryTapped(isDownloading: Bool) {
        if isDownloading {
            downloads.cancel(id: ModelDownloadCenter.Target.viPocketModel)
            return
        }
        guard isInstalled else {
            downloads.startViPocketModel()
            return
        }
        TTSVoicePreviewToggle.toggle(key: previewKey, request: .vipocket)
    }

    private func commitDeletion() {
        if TTSVoicePreviewPlayer.shared.isActive(previewKey) {
            TTSVoicePreviewPlayer.shared.stop()
        }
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
                TTSVoiceDeleteButton.toastDeleted(ViPocketModelStore.voiceName)
            } catch {
                TTSVoiceDeleteButton.toastDeleteFailed(ViPocketModelStore.voiceName, error)
            }
        }
    }
}
