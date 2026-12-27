import SwiftUI

/// **Sheet chọn giọng VieNeu** (1.3.900, mockup anh Bửu duyệt): chip "Nano | Turbo" (mở ra chọn sẵn model đang dùng),
/// rồi "Giọng của tôi" (giọng nhân bản của model đó), rồi Turbo "Đã tải" + "Chưa tải" (tuyển chọn đứng trước) / Nano "Giọng
/// có sẵn" (chung một gói nên không chia).
///
/// - Không có dòng tải model riêng: mỗi giọng có nút ⬇ của nó. Nano tải chung một gói ⇒ bấm ⬇ một giọng Nano thì **mọi**
///   hàng Nano cùng hiện tiến độ; Turbo tải model nếu thiếu rồi file của đúng giọng đó ⇒ tiến độ chỉ ở hàng đó.
/// - Chọn giọng = `TTSManager.selectVieNeuVoice` ⇒ model đi theo giọng (khác model thì trình đọc nạp lại engine).
/// - Thử giọng qua `VieNeuVoicePreviewPlayer`; sheet đóng thì dừng câu thử.
/// - Xoá giọng theo chuẩn chung (1.3.1395): giọng nhân bản + Turbo tải về đã có file ⇒ 🗑 cuối hàng + nhấn giữ
///   "Xoá giọng" (nhân bản kèm Đổi tên; Turbo xoá file riêng giọng, model giữ lại); Nano có sẵn chung gói / chưa tải /
///   đang tải ⇒ mục xoá khoá kèm lý do. Xoá cả gói Nano / Turbo ở trang Cài đặt VieNeu TTS ("Xoá tất cả dữ liệu …").
/// - Ô tìm theo tên giọng (`VoiceNameSearch`: bỏ dấu, "đ" = "d") lọc trong chip đang chọn; đang tìm thì ẩn hàng
///   "Nhân bản giọng đọc", nhóm không còn giọng nào khớp thì ẩn cả nhóm.
/// - Hàng đầu "Nhân bản giọng đọc" ⇒ `VieNeuVoiceCloneSheet` (1.3.901).
/// - Nhân bản chéo (1.3.937, `VieNeuVoiceCopyRunner`): nhấn giữ giọng chưa có bản ở model kia ⇒ "Tạo bản Turbo / Nano"
///   (`VieNeuVoiceRowMenu`); giọng tự tạo chưa có bản ở model kia hiện trong "Giọng của tôi" của chip đích với nút
///   (`VieNeuVoiceCopyRow`). Không có mẫu gốc ⇒ hỏi trước (tạo từ tiếng máy đọc). Bắt đầu ⇒ sheet sang chip đích; lượt
///   của giọng có sẵn hiện tạm một hàng tiến độ ở đó. Kết quả báo bằng toast từ runner.
struct VieNeuVoicePickerSheet: View {
    static let helpText: [LocalizedStringKey] = [
        "Nhẹ: Nano, khoảng 29 CPU-giây mỗi 1.000 ký tự. Vừa: Turbo, 37–43 (đo Minh Quân Pro, Mai Anh). Nặng: Turbo có mẫu dài, ước tính. Đo trên iPhone 11.",
        "Tạo bản Nano / Turbo: nhấn giữ một giọng chưa có bản ở model kia. Có mẫu gốc thì nhân bản từ mẫu; không có thì app cho giọng đó đọc một đoạn khoảng 15 giây rồi nhân bản từ tiếng máy đọc, nên có thể kém giống hơn. Bản mới được ghép cặp cho chế độ đọc lai Nano · Turbo."
    ]

    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @ObservedObject private var ttsManager = TTSManager.shared
    @State private var model: VieNeuModelChoice
    @State private var renaming: VieNeuVoiceEntry?
    @State private var renameText = ""
    @State private var pendingDeletion: VieNeuVoiceEntry?
    @State private var isClonePresented = false
    @State private var pendingSpokenCopy: VieNeuVoiceCopySource?
    @State private var query = ""
    /// Giọng dự phòng (1.3.945): chọn = chỉ lưu lựa chọn, không chuyển trình đọc chính; không có hàng nhân bản.
    let selectsForFallback: Bool
    /// Có ⇒ chọn giọng nguồn, không đụng giọng của trình đọc; không có hàng nhân bản.
    let source: TTSSourceVoiceSelection?
    @State private var fallbackToken = 0

    init(selectsForFallback: Bool = false, source: TTSSourceVoiceSelection? = nil) {
        self.selectsForFallback = selectsForFallback
        self.source = source
        _model = State(initialValue: source?.selected?.kind.vieNeuSelection?.model ?? VieNeuModelChoice.current)
    }

    private var directory: VieNeuVoiceDirectory { .shared }
    private var preview: VieNeuVoicePreviewPlayer { .shared }

    var body: some View {
        // Giọng trình đọc đang dùng — tính **một lần** mỗi lượt vẽ (`VieNeuModelChoice.current` kiểm file GGUF), không
        // theo từng hàng: sheet vẽ lại theo mỗi nhịp tiến độ tải.
        let _ = fallbackToken
        let reader = highlightedSelection
        NavigationStack {
            VStack(spacing: 0) {
                VieNeuChipBar(options: [(value: VieNeuModelChoice.nano, title: "Nano"), (value: .turbo, title: "Turbo")], selection: $model)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                List {
                    Group {
                        if normalizedQuery.isEmpty && !selectsForFallback && source == nil {
                            cloneEntryRow
                        }
                        if model == .nano {
                            nanoSections(reader: reader)
                        } else {
                            turboSections(reader: reader)
                        }
                    }
                    .glassSheetRows()
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm theo tên giọng")
            .pageTitle("Giọng đọc", help: Self.helpText)
        }
        .onAppear {
            directory.reload()
            VieNeuCoreMLAccelerator.shared.refresh()
        }
        .onDisappear { preview.finishSession() }
        .onChange(of: preview.failureToken) { _, _ in
            ToastManager.shared.show(message: preview.failureMessage, type: .error)
        }
        .glassPremeasuredSheet(isPresented: $isClonePresented, key: "Nhân bản giọng", onDismiss: { model = VieNeuModelChoice.current }) {
            VieNeuVoiceCloneSheet(target: Self.defaultCloneTarget)
        }
        .alert("Đổi tên giọng", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Tên giọng", text: $renameText)
            Button("Lưu") { commitRename() }
            Button("Huỷ", role: .cancel) { renaming = nil }
        } message: {
            Text("Tên mới phải khác các giọng đang có.")
        }
        .confirmationDialog(
            "Tạo bản \(pendingSpokenCopy?.target.label ?? "") của “\(pendingSpokenCopy?.name ?? "")”?",
            isPresented: Binding(get: { pendingSpokenCopy != nil }, set: { if !$0 { pendingSpokenCopy = nil } }),
            titleVisibility: .visible
        ) {
            Button("Tạo bản \(pendingSpokenCopy?.target.label ?? "")") {
                if let source = pendingSpokenCopy { launchCopy(source) }
                pendingSpokenCopy = nil
            }
            Button("Huỷ", role: .cancel) { pendingSpokenCopy = nil }
        } message: {
            Text("Giọng này không có mẫu gốc. App cho giọng đọc một đoạn khoảng 15 giây rồi nhân bản từ tiếng đó — bản mới có thể kém giống hơn.")
        }
        .ttsVoiceDeleteConfirmation(
            name: pendingDeletion?.name ?? "",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            message: pendingDeletion?.isMine == true
                ? "Xoá giọng nhân bản này cùng mẫu âm thanh đã lưu. Model và các giọng khác "
                    + "vẫn giữ; không khôi phục được."
                : "Xoá file của giọng Turbo này khỏi máy. Model Turbo và giọng nhân bản vẫn "
                    + "giữ; tải lại bằng nút ⬇ của giọng.",
            onDelete: { commitDeletion() }
        )
    }

    /// Giọng gắn ✓.
    private var highlightedSelection: VieNeuVoiceSelection? {
        if let source { return source.selected?.kind.vieNeuSelection }
        if ttsManager.tool == "vieneu" {
            return VieNeuVoiceSelection(model: VieNeuModelChoice.current, voiceId: ttsManager.selectedVoice)
        }
        return selectsForFallback ? VieNeuVoiceSummaryRow.displayedSelection(tool: "", selectedVoice: "") : nil
    }

    // MARK: - Nhóm

    private var cloneEntryRow: some View {
        TTSVoiceListActionRow(title: "Nhân bản giọng đọc", systemImage: "wand.and.stars") {
            preview.stop()
            isClonePresented = true
        }
    }

    /// Mặc định "Dùng cho" của sheet nhân bản = model đang đọc.
    private static var defaultCloneTarget: VieNeuVoiceCloneFlow.Target {
        VieNeuModelChoice.current == .turbo ? .turbo : .nano
    }

    private var normalizedQuery: String { VoiceNameSearch.normalize(query) }

    private func filtered(_ entries: [VieNeuVoiceEntry]) -> [VieNeuVoiceEntry] {
        let query = normalizedQuery
        guard !query.isEmpty else { return entries }
        return entries.filter { VoiceNameSearch.matches($0.name, normalizedQuery: query) }
    }

    /// Đang tìm mà chip hiện tại không còn giọng nào khớp.
    private var noMatchSection: some View {
        Section {
            Text("Không có giọng nào tên “\(query.trimmingCharacters(in: .whitespaces))”.")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private func nanoSections(reader: VieNeuVoiceSelection?) -> some View {
        let mine = filtered(directory.nanoMine)
        let copies = copyRows(target: .nano)
        let presets = filtered(directory.nanoPresets)
        if !mine.isEmpty || !copies.isEmpty {
            Section("Giọng của tôi") {
                rows(mine, reader: reader)
                copyRowViews(copies)
            }
        }
        if !presets.isEmpty {
            Section("Giọng có sẵn") { rows(presets, reader: reader) }
        }
        if mine.isEmpty, copies.isEmpty, presets.isEmpty, !normalizedQuery.isEmpty {
            noMatchSection
        }
    }

    @ViewBuilder
    private func turboSections(reader: VieNeuVoiceSelection?) -> some View {
        if !directory.isTurboRuntimeAvailable {
            Section {
                Text("Bản build này chưa có audio.cpp nên chưa dùng được giọng Turbo.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        let query = normalizedQuery
        let mine = filtered(directory.turboMine)
        let copies = copyRows(target: .turbo)
        let catalog = filtered(directory.turboFeatured + directory.turboOthers)
        let downloaded = catalog.filter { directory.isReady($0) }
        let missing = catalog.filter { !directory.isReady($0) }
        if !mine.isEmpty || !copies.isEmpty {
            Section("Giọng của tôi") {
                rows(mine, reader: reader)
                copyRowViews(copies)
            }
        }
        if !downloaded.isEmpty {
            Section("Đã tải") { rows(downloaded, reader: reader) }
        }
        if !missing.isEmpty {
            Section("Chưa tải") { rows(missing, reader: reader) }
        }
        if mine.isEmpty, copies.isEmpty, catalog.isEmpty, !query.isEmpty {
            noMatchSection
        }
    }

    /// Hàng "Tạo bản …" của chip `target`: giọng tự tạo của model kia chưa có bản ở đây, cộng lượt đang chạy của giọng có
    /// sẵn (để thấy tiến độ sau khi sheet tự sang chip đích).
    private func copyRows(target: VieNeuModelChoice) -> [VieNeuVoiceCopySource] {
        let query = normalizedQuery
        var list = (target == .turbo ? directory.nanoWithoutTurbo : directory.turboWithoutNano)
            .filter { VoiceNameSearch.matches($0.name, normalizedQuery: query) }
        if let running = VieNeuVoiceCopyRunner.shared.job, running.target == target, !list.contains(where: { $0.id == running.id }) {
            list.insert(running, at: 0)
        }
        return list
    }

    private func copyRowViews(_ sources: [VieNeuVoiceCopySource]) -> some View {
        ForEach(sources) { source in
            VieNeuVoiceCopyRow(source: source, entries: downloads.entries) { startCopy(source) }
        }
    }

    private func rows(_ entries: [VieNeuVoiceEntry], reader: VieNeuVoiceSelection?) -> some View {
        ForEach(entries) { entry in
            row(entry, isSelected: entry.selection == reader)
        }
    }

    @ViewBuilder
    private func row(_ entry: VieNeuVoiceEntry, isSelected: Bool) -> some View {
        let isReady = directory.isReady(entry)
        let accelerator = VieNeuCoreMLAccelerator.shared
        // Nano: tải giọng = gói Nano + gói Tăng tốc Core ML (luôn bật, 1.3.919) ⇒ "cần tải" cộng cả gói Core ML còn thiếu.
        let coreMLMissing = entry.model == .nano && !accelerator.isPackageComplete ? VieNeuCoreMLPackage.downloadSizeEstimate : 0
        let download = downloads.entry(id: directory.downloadTarget(for: entry))
        // Chuẩn xoá chung (1.3.1395): clone + Turbo tải về đã có file ⇒ 🗑 + nhấn giữ; đang
        // tải ⇒ khoá cả hai; Nano có sẵn chung gói / Turbo chưa tải ⇒ mục xoá khoá kèm lý do.
        let isDownloading = download?.state.isRunning ?? false
        // Biểu thức một dòng: hàng là `@ViewBuilder`, gán trong if/else không biên dịch được.
        let deleteState: TTSVoiceDeleteButton.State = isDownloading
            ? .locked(reason: "đang tải")
            : (entry.isMine || directory.isTurboVoiceDownloaded(entry)
                ? .enabled { pendingDeletion = entry }
                : (entry.model == .nano
                    ? .locked(reason: "dùng chung gói Nano", showsButton: false)
                    : .locked(reason: "chưa tải giọng này")))
        let listRow = VieNeuVoiceListRow(
            entry: entry,
            isSelected: isSelected,
            isReady: isReady,
            missingBytes: directory.missingBytes(for: entry) + coreMLMissing,
            download: download,
            isPreviewing: preview.isActive(entry.id),
            coreMLStage: entry.model == .nano && isReady ? accelerator.stageText.map { ($0, accelerator.stageFraction) } : nil,
            onPrimary: { primaryTapped(entry) },
            onSelect: { select(entry) },
            deleteState: deleteState
        )
        listRow.modifier(VieNeuVoiceRowMenu(
            entry: entry,
            copySource: directory.copySource(for: entry),
            canCopy: isReady && !VieNeuVoiceCopyRunner.shared.isRunning,
            deleteState: deleteState,
            onCopy: { startCopy($0) },
            onRename: {
                renameText = entry.name
                renaming = entry
            }
        ))
    }

    // MARK: - Hành động

    /// Nút tròn: đang tải ⇒ huỷ; đang thử ⇒ dừng; thiếu dữ liệu ⇒ tải; còn lại ⇒ thử giọng.
    private func primaryTapped(_ entry: VieNeuVoiceEntry) {
        let target = directory.downloadTarget(for: entry)
        if downloads.isRunning(id: target) {
            downloads.cancel(id: target)
            return
        }
        if preview.isActive(entry.id) {
            preview.stop()
            return
        }
        guard directory.isReady(entry) else {
            guard entry.model == .nano || directory.isTurboRuntimeAvailable else {
                ToastManager.shared.show(message: "Bản build này chưa có audio.cpp nên chưa dùng được giọng Turbo.", type: .info)
                return
            }
            directory.startDownload(for: entry)
            return
        }
        if preview.play(entry.selection) == .blockedByReader {
            ToastManager.shared.show(message: "Đang phát truyện. Dừng phát rồi thử giọng.", type: .info)
        }
    }

    /// Có mẫu gốc ⇒ tạo luôn; không có ⇒ hỏi trước (tạo từ tiếng máy đọc).
    private func startCopy(_ source: VieNeuVoiceCopySource) {
        if source.hasSample {
            launchCopy(source)
        } else {
            pendingSpokenCopy = source
        }
    }

    /// Bắt đầu lượt; không chạy được ⇒ toast lý do. Chạy được ⇒ sang chip đích để thấy tiến độ.
    private func launchCopy(_ source: VieNeuVoiceCopySource) {
        preview.stop()
        if let reason = VieNeuVoiceCopyRunner.shared.run(source) {
            ToastManager.shared.show(message: reason, type: .info)
            return
        }
        model = source.target
    }

    private func select(_ entry: VieNeuVoiceEntry) {
        guard directory.isReady(entry) else { return }
        if let source {
            source.select(optionId: TTSSourceVoiceSelection.optionId(for: entry.selection))
            return
        }
        if selectsForFallback {
            VieNeuVoiceSelection.store(entry.selection)
            fallbackToken += 1
            return
        }
        ttsManager.selectVieNeuVoice(entry.selection)
        VieNeuHybridPairProvisioner.shared.voiceSelectedByUser()
    }


    private func commitRename() {
        guard let entry = renaming else { return }
        renaming = nil
        do {
            try VieNeuCustomVoiceActions.rename(entry, to: renameText)
        } catch {
            ToastManager.shared.show(
                message: "Lỗi đổi tên giọng “\(entry.name)”: \(error.localizedDescription)", type: .error
            )
        }
    }

    /// Xoá giọng nhân bản (kho giọng của model đó) hoặc file giọng Turbo tải về (model giữ
    /// lại) — dừng câu thử của giọng đó trước (dùng chung runtime).
    private func commitDeletion() {
        guard let entry = pendingDeletion else { return }
        pendingDeletion = nil
        if preview.isActive(entry.id) { preview.stop() }
        if entry.isMine {
            do {
                try VieNeuCustomVoiceActions.delete(entry)
                TTSVoiceDeleteButton.toastDeleted(entry.name)
            } catch {
                TTSVoiceDeleteButton.toastDeleteFailed(entry.name, error)
            }
        } else {
            Task {
                do {
                    try await VieNeuModelDataRemover.deleteTurboVoice(voiceId: entry.selection.voiceId)
                    TTSVoiceDeleteButton.toastDeleted(entry.name)
                } catch {
                    TTSVoiceDeleteButton.toastDeleteFailed(entry.name, error)
                }
            }
        }
    }
}

extension View {
    /// Trình bày sheet chọn giọng VieNeu (kính, vuốt xuống đóng) — Cài đặt TTS gắn ở gốc `Form`.
    func vieNeuVoicePickerSheet(
        isPresented: Binding<Bool>, selectsForFallback: Bool = false, source: TTSSourceVoiceSelection? = nil
    ) -> some View {
        sheet(isPresented: isPresented) {
            Group {
                VieNeuVoicePickerSheet(selectsForFallback: selectsForFallback, source: source)
                    .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
    }
}
