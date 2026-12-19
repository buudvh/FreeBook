import SwiftUI

/// Danh sách giọng của sheet chọn giọng **DongLao Việt–Anh** — 40 giọng preset
/// (`DongLaoVoiceCatalog.voices`), hàng dùng chung `TTSVoiceListRow` như ViPocket / vtts (nút tròn
/// 36 pt bên trái, badge Nhẹ, ✓ giọng đang chọn, hàng kính `glassSheetRows`, ô tìm lọc theo tên).
///
/// Hai tầng tải, mỗi hàng tự tính trạng thái của nó:
/// - Chưa có model ⇒ ⬇ tải model dùng chung (~60,4 MB) qua `ModelDownloadCenter`
///   (`Target.dongLaoModel`); mọi hàng cùng hiện tiến độ model, bấm ■ = huỷ tải model.
/// - Có model, giọng chưa tải ⇒ ⬇ tải riêng giọng đó (tải lười, `Target.dongLaoVoice(id)`);
///   đang tải ⇒ ■ kèm tiến độ trên hàng, bấm = huỷ. Chưa tải đủ thì thân hàng mờ, không chọn được.
/// - Đủ model + giọng ⇒ ▶ thử giọng (`TTSVoicePreviewPlayer`, bấm nữa = dừng), chạm hàng = chọn
///   giọng qua `TTSManager.selectDongLaoVoice` (trình đọc khác DongLao thì chỉ lưu cho giọng dự
///   phòng — mở từ màn Giọng dự phòng). Dòng phụ giọng đã tải là giới tính · tuổi · cao độ
///   (`Voice.subtitle` của catalog).
/// - Xoá theo chuẩn chung (1.3.1395): preset đã tải + clone ⇒ 🗑 cuối hàng + nhấn giữ "Xoá giọng" (clone kèm Đổi
///   tên; preset xoá từng file `DongLaoModelStore.deleteVoice`, giữ model/clone/encoder); đang tải / chưa tải ⇒ khoá
///   kèm lý do. Xoá model: nút cuối danh sách (hiện cả khi đang tìm, hỏi lại) — xoá model + preset đã tải + decoder
///   Core ML; giọng clone + gói encoder giữ nguyên.
/// - Clone giọng: hàng đầu "Nhân bản giọng đọc" (khuôn VieNeu) ⇒ `DongLaoVoiceCloneSheet`; giọng clone ở mục riêng.
struct DongLaoVoicePickerList: View {
    /// Chữ ô tìm (chưa chuẩn hoá).
    let query: String
    /// `true` ⇒ nhúng trong sheet Giọng đọc offline gom (1.3.1397): không `List` riêng,
    /// không hàng nhân bản / mục không khớp (sheet gom lo), tiêu đề mục có tiền tố
    /// "DongLao", ✓ chỉ khi trình đọc là DongLao, chạm giọng = đổi trình + giọng
    /// nguyên tử. Nhân bản từ hàng "Thêm giọng" của sheet gom xong thì sheet gom tăng
    /// `refreshToken` để danh sách giọng clone đọc lại.
    var isEmbedded = false
    var refreshToken = 0

    @ObservedObject var downloads = ModelDownloadCenter.shared
    @ObservedObject var ttsManager = TTSManager.shared
    /// Giọng đang chọn. `@State` vì chọn cho giọng dự phòng chỉ ghi `UserDefaults` (không quan sát
    /// được) ⇒ dấu ✓ phải tự đổi; đọc lại mỗi lần danh sách hiện (khuôn vtts).
    @State var selectedID = TTSManager.dongLaoVoiceID
    @State var isModelInstalled = DongLaoModelStore.isInstalled
    @State var showingDeleteConfirmation = false
    @State private var isClonePresented = false
    @State var clonedVoices: [DongLaoVoiceCatalog.Voice] = []
    @State var cloneToDelete: DongLaoVoiceCatalog.Voice?
    @State var presetToDelete: DongLaoVoiceCatalog.Voice?
    @State var renamingClone: DongLaoVoiceCatalog.Voice?
    @State var renameText = ""
    /// Hàng đầu danh sách: "Nhân bản giọng đọc" (đũa thần, chữ màu nhấn, chevron) — khuôn VieNeu.
    var cloneEntryRow: some View {
        Section {
            Button {
                TTSVoicePreviewPlayer.shared.stop()
                isClonePresented = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36)
                    Text("Nhân bản giọng đọc")
                        .font(.body)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .foregroundColor(.accentColor)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// Hàng giọng clone: đủ model ⇒ ▶ thử giọng + chạm chọn như preset; 🗑 xoá giọng clone.
    /// Chưa có model ⇒ ⬇ tải model (giọng clone không cần tải riêng).
    func cloneRow(_ voice: DongLaoVoiceCatalog.Voice) -> some View {
        let previewKey = Self.previewKey(voice)
        let downloading = modelEntry?.state.isRunning == true
        return TTSVoiceListRow(
            name: voice.name,
            detail: isModelInstalled ? voice.subtitle : "chưa tải model",
            progress: downloading ? modelEntry.map { Self.progress(of: $0) } : nil,
            isReady: isModelInstalled,
            isSelected: isSelected(voice),
            primary: downloading ? .downloading
                : isModelInstalled
                    ? (TTSVoicePreviewPlayer.shared.isActive(previewKey) ? .stop : .play)
                    : .download,
            badge: .light,
            onPrimary: {
                if downloading {
                    downloads.cancel(id: ModelDownloadCenter.Target.dongLaoModel)
                } else if isModelInstalled {
                    TTSVoicePreviewToggle.toggle(key: previewKey, request: .donglao(voiceId: voice.id))
                } else {
                    downloads.startDongLaoModel(voiceID: DongLaoModelStore.defaultVoiceID)
                }
            },
            onSelect: { select(voice, switchesReaderTool: isEmbedded) },
            deleteState: .enabled { cloneToDelete = voice }
        )
        .contextMenu {
            Button {
                renameText = voice.name
                renamingClone = voice
            } label: {
                Label("Đổi tên", systemImage: "pencil")
            }
            TTSVoiceDeleteButton.MenuItem(state: .enabled { cloneToDelete = voice })
        }
    }

    private var modelEntry: ModelDownloadCenter.Entry? {
        downloads.entry(id: ModelDownloadCenter.Target.dongLaoModel)
    }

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
        .onAppear {
            selectedID = ttsManager.dongLaoDisplayedVoice().id
            isModelInstalled = DongLaoModelStore.isInstalled
            clonedVoices = DongLaoClonedVoiceStore.voices()
            DongLaoCoreMLRoute.shared.refreshStatus()
        }
        .glassPremeasuredSheet(isPresented: $isClonePresented, key: "Nhân bản giọng DongLao") {
            DongLaoVoiceCloneSheet { voice in
                clonedVoices = DongLaoClonedVoiceStore.voices()
                select(voice)
            }
        }
        .ttsVoiceDeleteConfirmation(
            name: cloneToDelete?.name ?? "",
            isPresented: Binding(
                get: { cloneToDelete != nil },
                set: { if !$0 { cloneToDelete = nil } }
            ),
            message: "Xoá giọng clone này khỏi máy. Model, giọng preset và gói encoder vẫn "
                + "giữ; không khôi phục được.",
            onDelete: {
                if let cloneToDelete { deleteDongLaoVoice(cloneToDelete, isClone: true) }
                cloneToDelete = nil
            }
        )
        .ttsVoiceDeleteConfirmation(
            name: presetToDelete?.name ?? "",
            isPresented: Binding(
                get: { presetToDelete != nil },
                set: { if !$0 { presetToDelete = nil } }
            ),
            message: "Xoá file của giọng preset này khỏi máy. Model, giọng clone và gói "
                + "encoder vẫn giữ; tải lại bằng nút ⬇ của giọng.",
            onDelete: {
                if let presetToDelete { deleteDongLaoVoice(presetToDelete, isClone: false) }
                presetToDelete = nil
            }
        )
        .alert("Đổi tên giọng", isPresented: Binding(
            get: { renamingClone != nil }, set: { if !$0 { renamingClone = nil } }
        )) {
            TextField("Tên giọng", text: $renameText)
            Button("Lưu") { commitRenameClone() }
            Button("Huỷ", role: .cancel) { renamingClone = nil }
        } message: {
            Text("Tên mới phải khác các giọng đang có.")
        }
        .onDisappear { if !isEmbedded { TTSVoicePreviewPlayer.shared.finishSession() } }
        .onChange(of: downloads.isBusy) { _, _ in
            isModelInstalled = DongLaoModelStore.isInstalled
        }
        .onChange(of: refreshToken) { _, _ in
            selectedID = ttsManager.dongLaoDisplayedVoice().id
            isModelInstalled = DongLaoModelStore.isInstalled
            clonedVoices = DongLaoClonedVoiceStore.voices()
        }
        .confirmationDialog(
            "Xoá model DongLao?",
            isPresented: $showingDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Xoá model", role: .destructive) { commitDeletion() }
            Button("Huỷ", role: .cancel) {}
        } message: {
            Text("Xoá model DongLao (60,4 MB), các giọng preset đã tải và gói decoder Core ML khỏi máy. Giọng clone, gói encoder và bộ phiên âm dùng chung với VieNeu / ViPocket vẫn giữ; tải lại bằng nút ⬇ của một giọng bất kỳ.")
        }
    }

    /// Trạng thái decoder Core ML: luôn tự động tải gói (~46,4 MB) + biên dịch + tự
    /// kiểm ở nền khi đọc DongLao, xong mới dùng; chưa sẵn sàng / lỗi thì đọc ggml.
    var coreMLSection: some View {
        Section {
            Text(DongLaoCoreMLRoute.shared.statusLine)
                .font(.footnote)
                .foregroundStyle(.secondary)
        } header: {
            Text(isEmbedded ? "DongLao · Decoder Core ML" : "Decoder Core ML")
        } footer: {
            Text("Tự động: tải gói decoder (~46,4 MB) + biên dịch + tự kiểm ở nền, qua mới dùng, lỗi thì đọc ggml như thường.")
        }
    }

    // MARK: - Hàng

    /// Trạng thái một hàng lúc vẽ — tính một lần để nút tròn, dòng phụ và tiến độ không lệch nhau.
    private enum RowState {
        /// Đang tải model dùng chung (mọi hàng cùng trạng thái này).
        case downloadingModel(ModelDownloadCenter.Entry)
        /// Chưa có model.
        case modelMissing
        /// Đang tải riêng giọng này.
        case downloadingVoice(ModelDownloadCenter.Entry)
        /// Có model, giọng chưa tải.
        case voiceMissing
        /// Đủ model + giọng, dùng được ngay.
        case ready
    }

    private func state(of voice: DongLaoVoiceCatalog.Voice) -> RowState {
        if let entry = downloads.entry(id: ModelDownloadCenter.Target.dongLaoVoice(voice.id)),
           entry.state.isRunning {
            return .downloadingVoice(entry)
        }
        guard isModelInstalled else {
            if let modelEntry, modelEntry.state.isRunning {
                return .downloadingModel(modelEntry)
            }
            return .modelMissing
        }
        return DongLaoModelStore.isVoiceInstalled(voiceID: voice.id) ? .ready : .voiceMissing
    }

    func row(_ voice: DongLaoVoiceCatalog.Voice) -> some View {
        let state = state(of: voice)
        let previewKey = Self.previewKey(voice)
        // Chuẩn xoá chung: file giọng đã tải ⇒ 🗑 + nhấn giữ xoá từng giọng preset; đang tải
        // model/giọng ⇒ khoá cả hai; chưa tải giọng ⇒ mục xoá khoá kèm lý do.
        let deleteState: TTSVoiceDeleteButton.State
        switch state {
        case .downloadingModel, .downloadingVoice:
            deleteState = .locked(reason: "đang tải")
        case .ready:
            deleteState = .enabled { presetToDelete = voice }
        case .modelMissing where DongLaoModelStore.isVoiceInstalled(voiceID: voice.id):
            deleteState = .enabled { presetToDelete = voice }
        case .modelMissing, .voiceMissing:
            deleteState = .locked(reason: "chưa tải giọng này")
        }
        return TTSVoiceListRow(
            name: voice.name,
            detail: detailText(voice, state: state),
            progress: progress(state),
            isReady: isReady(state),
            isSelected: isSelected(voice),
            primary: primary(state, previewKey: previewKey),
            badge: .light,
            onPrimary: { primaryTapped(voice, state: state, previewKey: previewKey) },
            onSelect: { select(voice, switchesReaderTool: isEmbedded) },
            deleteState: deleteState
        )
        .contextMenu { TTSVoiceDeleteButton.MenuItem(state: deleteState) }
    }

    private func isReady(_ state: RowState) -> Bool {
        if case .ready = state { return true }
        return false
    }

    private func primary(_ state: RowState, previewKey: String) -> TTSVoiceListRow.Primary {
        switch state {
        case .downloadingModel, .downloadingVoice:
            return .downloading
        case .modelMissing, .voiceMissing:
            return .download
        case .ready:
            return TTSVoicePreviewPlayer.shared.isActive(previewKey) ? .stop : .play
        }
    }

    private func progress(_ state: RowState) -> TTSVoiceListRow.Progress? {
        switch state {
        case .downloadingModel(let entry), .downloadingVoice(let entry):
            return Self.progress(of: entry)
        case .modelMissing, .voiceMissing, .ready:
            return nil
        }
    }

    private func detailText(_ voice: DongLaoVoiceCatalog.Voice, state: RowState) -> String {
        switch state {
        case .ready:
            return voice.subtitle
        case .voiceMissing:
            if let entry = downloads.entry(id: ModelDownloadCenter.Target.dongLaoVoice(voice.id)),
               case .failed(let message) = entry.state {
                return "Tải giọng lỗi: \(message)"
            }
            return "chưa tải giọng"
        case .modelMissing:
            if let modelEntry, case .failed(let message) = modelEntry.state {
                return "Tải model lỗi: \(message)"
            }
            let missingMB = Double(DongLaoModelStore.missingByteCount) / 1_048_576
            return String(format: "chưa tải model · cần tải khoảng %.1f MB", missingMB)
        case .downloadingModel, .downloadingVoice:
            return ""
        }
    }

    /// Tiến độ theo byte như hàng ViPocket: "Đang tải 37% · 30 / 60 MB"; đang xếp hàng thì nói rõ.
    private static func progress(of entry: ModelDownloadCenter.Entry) -> TTSVoiceListRow.Progress {
        if entry.isQueued {
            return TTSVoiceListRow.Progress(text: "Đang chờ lượt tải khác…", fraction: nil)
        }
        if entry.totalBytes > 0 {
            return TTSVoiceListRow.Progress(text: VieNeuSizeFormatter.progress(entry), fraction: entry.fraction)
        }
        return TTSVoiceListRow.Progress(text: "Đang tải…", fraction: entry.fraction)
    }

    static func previewKey(_ voice: DongLaoVoiceCatalog.Voice) -> String {
        "donglao:\(voice.id)"
    }

    // MARK: - Hành động

    /// Nút tròn theo trạng thái hàng: đang tải ⇒ huỷ đúng lượt đó; thiếu model/giọng ⇒ tải tầng
    /// thiếu; đủ ⇒ thử / dừng thử giọng.
    private func primaryTapped(_ voice: DongLaoVoiceCatalog.Voice, state: RowState, previewKey: String) {
        switch state {
        case .downloadingModel:
            downloads.cancel(id: ModelDownloadCenter.Target.dongLaoModel)
        case .downloadingVoice:
            downloads.cancel(id: ModelDownloadCenter.Target.dongLaoVoice(voice.id))
        case .modelMissing:
            downloads.startDongLaoModel(voiceID: voice.id)
        case .voiceMissing:
            downloads.startDongLaoVoice(voiceID: voice.id)
        case .ready:
            TTSVoicePreviewToggle.toggle(key: previewKey, request: .donglao(voiceId: voice.id))
        }
    }

    /// Chọn giọng; `switchesReaderTool` (chạm hàng trong sheet gom) thì đổi trình đọc
    /// sang DongLao nguyên tử — kể cả khi giọng đã là giọng DongLao đã lưu. Đường nội
    /// bộ (xoá giọng đang chọn ⇒ trỏ về giọng dự phòng) không đổi trình đọc.
    func select(_ voice: DongLaoVoiceCatalog.Voice, switchesReaderTool: Bool = false) {
        let switchesTool = switchesReaderTool && ttsManager.tool != DongLaoModelStore.tool
        guard selectedID != voice.id || switchesTool else { return }
        selectedID = voice.id
        if switchesTool {
            ttsManager.selectOfflineVoice(tool: DongLaoModelStore.tool) {
                ttsManager.selectDongLaoVoice(voice)
            }
        } else {
            ttsManager.selectDongLaoVoice(voice)
        }
    }

    /// ✓ của hàng: sheet gom chỉ hiện khi trình đọc đang là DongLao; sheet riêng (kể
    /// cả mở từ giọng dự phòng) giữ ✓ ở giọng DongLao đã lưu như cũ.
    func isSelected(_ voice: DongLaoVoiceCatalog.Voice) -> Bool {
        selectedID == voice.id && (!isEmbedded || ttsManager.tool == DongLaoModelStore.tool)
    }

    private func commitDeletion() {
        TTSVoicePreviewPlayer.shared.stop()
        // Đang đọc bằng DongLao (trình đọc chính hoặc giọng dự phòng) thì dừng phiên trước:
        // xoá model dưới chân phiên đang chạy là đoạn kế lỗi từng đoạn (khuôn ViPocket).
        let tts = TTSManager.shared
        let usesDongLao = tts.tool == DongLaoModelStore.tool
            || TTSOnlineFallbackSettings.engine == .donglao
        if usesDongLao, tts.isPlaying || tts.showFloatingWidget {
            tts.stop()
        }
        Task { @MainActor in
            // Chờ engine nhả xong mới xoá file (nhả ngoài main, không đứng UI).
            await DongLaoTTSService.shared.releaseRuntimeAndWait()
            do {
                try DongLaoModelStore.deleteModel()
                isModelInstalled = DongLaoModelStore.isInstalled
                // Bỏ tiếng đệm đã tổng hợp — không phát lại tiếng của model vừa xoá.
                TTSManager.shared.clearPrefetchCache()
                ToastManager.shared.show(message: "Đã xoá model DongLao.", type: .success)
            } catch {
                ToastManager.shared.show(
                    message: "Lỗi xoá model DongLao: \(error.localizedDescription)",
                    type: .error
                )
            }
        }
    }
}
