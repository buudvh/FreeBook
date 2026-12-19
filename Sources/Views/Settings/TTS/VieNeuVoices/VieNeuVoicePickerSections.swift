import SwiftUI

/// Các mục giọng **VieNeu** của một model (Nano hoặc Turbo) — thân của `List` trong
/// sheet chọn giọng VieNeu riêng (chip Nano | Turbo đổi `model`) và nhúng thẳng vào
/// `List` của sheet Giọng đọc offline gom (1.3.1397, hai khối Nano + Turbo, lọc theo
/// loại/cỡ). Hàng giọng, nghe thử, tải, xoá, đổi tên, nhân bản chéo giữ nguyên logic
/// của sheet cũ; chọn giọng = `TTSManager.selectVieNeuVoice` (model đi theo giọng,
/// đổi trình nguyên tử sẵn) trừ khi `selectsForFallback` (chỉ lưu cho giọng dự phòng).
struct VieNeuVoicePickerSections: View {
    /// Model của khối này.
    let model: VieNeuModelChoice
    /// Chữ ô tìm (chưa chuẩn hoá).
    let query: String
    /// Giọng dự phòng (1.3.945): chọn = chỉ lưu lựa chọn, không chuyển trình đọc chính;
    /// không có hàng nhân bản.
    var selectsForFallback = false
    /// `true` ⇒ nhúng trong sheet gom: không hàng nhân bản / mục không khớp (sheet gom
    /// lo), tiêu đề mục có tiền tố "VieNeu Nano" / "VieNeu Turbo".
    var isEmbedded = false
    /// Nhân bản chéo bắt đầu ⇒ nơi chứa chuyển sang model đích để thấy tiến độ (sheet
    /// riêng: sang chip đích; sheet gom: lọc loại = model đích).
    var onCopyLaunched: ((VieNeuModelChoice) -> Void)? = nil
    /// Sheet nhân bản đóng (sheet riêng dùng để sang chip model đang đọc).
    var onCloneDismissed: (() -> Void)? = nil

    @ObservedObject private var downloads = ModelDownloadCenter.shared
    @ObservedObject private var ttsManager = TTSManager.shared
    @State private var renaming: VieNeuVoiceEntry?
    @State private var renameText = ""
    @State private var pendingDeletion: VieNeuVoiceEntry?
    @State private var isClonePresented = false
    @State private var pendingSpokenCopy: VieNeuVoiceCopySource?
    @State private var fallbackToken = 0

    private var directory: VieNeuVoiceDirectory { .shared }
    private var preview: VieNeuVoicePreviewPlayer { .shared }

    var body: some View {
        // Giọng trình đọc đang dùng — tính **một lần** mỗi lượt vẽ (`VieNeuModelChoice.current`
        // kiểm file GGUF), không theo từng hàng: danh sách vẽ lại theo mỗi nhịp tiến độ tải.
        let _ = fallbackToken
        let reader: VieNeuVoiceSelection? = ttsManager.tool == "vieneu"
            ? VieNeuVoiceSelection(model: VieNeuModelChoice.current, voiceId: ttsManager.selectedVoice)
            : (selectsForFallback ? VieNeuVoiceSummaryRow.displayedSelection(tool: "", selectedVoice: "") : nil)
        Group {
            if normalizedQuery.isEmpty, !selectsForFallback, !isEmbedded {
                cloneEntryRow
            }
            if model == .nano {
                nanoSections(reader: reader)
            } else {
                turboSections(reader: reader)
            }
        }
        .glassPremeasuredSheet(isPresented: $isClonePresented, key: "Nhân bản giọng", onDismiss: { onCloneDismissed?() }) {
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

    private func sectionTitle(_ title: String) -> String {
        isEmbedded ? "VieNeu \(model == .nano ? "Nano" : "Turbo") · \(title)" : title
    }

    // MARK: - Nhóm

    /// Hàng đầu danh sách: "Nhân bản giọng đọc" (đũa thần, chữ màu nhấn, chevron) ⇒ sheet nhân bản.
    /// Sheet gom ẩn hàng này (nhân bản qua hàng "Thêm giọng").
    private var cloneEntryRow: some View {
        Section {
            Button {
                preview.stop()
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
            Section {
                rows(mine, reader: reader)
                copyRowViews(copies)
            } header: { Text(sectionTitle("Giọng của tôi")) }
        }
        if !presets.isEmpty {
            Section { rows(presets, reader: reader) } header: { Text(sectionTitle("Giọng có sẵn")) }
        }
        if mine.isEmpty, copies.isEmpty, presets.isEmpty, !normalizedQuery.isEmpty, !isEmbedded {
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
        let featured = filtered(directory.turboFeatured)
        let others = filtered(directory.turboOthers)
        if !mine.isEmpty || !copies.isEmpty {
            Section {
                rows(mine, reader: reader)
                copyRowViews(copies)
            } header: { Text(sectionTitle("Giọng của tôi")) }
        }
        if !featured.isEmpty {
            Section { rows(featured, reader: reader) } header: { Text(sectionTitle("Tuyển chọn")) }
        }
        if !others.isEmpty {
            Section { rows(others, reader: reader) } header: { Text(sectionTitle("Giọng khác")) }
        }
        if mine.isEmpty, copies.isEmpty, featured.isEmpty, others.isEmpty, !query.isEmpty, !isEmbedded {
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
        onCopyLaunched?(source.target)
    }

    private func select(_ entry: VieNeuVoiceEntry) {
        guard directory.isReady(entry) else { return }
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
