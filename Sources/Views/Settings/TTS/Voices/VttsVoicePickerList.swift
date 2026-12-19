import SwiftUI
import UniformTypeIdentifiers

/// Danh sách giọng của sheet chọn giọng **vtts Việt–Anh** (2026-11-20, mockup anh Bửu duyệt; giọng tự nhập 1.3.1043 —
/// chép khuôn `NghiVoicePickerList`):
/// - Hàng đầu "Nhập giọng từ file .vtts" ⇒ bộ chọn file (`DocumentPickerPresenter` — `.fileImporter` không trả kết quả
///   trong LiveContainer) ⇒ `VttsImportedVoiceRepository.importVoice` (nạp thử bằng runtime vtts trước khi nhận).
/// - "Có sẵn trong app" (`VttsVoice.bundled`, không tải / xoá), "Tải thêm" (`VttsVoice.downloadable`, 1.3.1304 — khuôn hàng
///   giọng NghiTTS: ⬇ tải, ■ kèm tiến độ khi đang tải (bấm = huỷ), ▶ + 🗑 khi đã tải; chưa tải thì không chọn được),
///   "Giọng của tôi" (giọng tự nhập: dòng phụ dung lượng, nút 🗑 cuối hàng hoặc nhấn giữ ⇒ "Xoá giọng", hỏi lại).
/// - Mọi hàng: badge Nhẹ, ▶ thử giọng (`TTSVoicePreviewPlayer`, đường `VttsTTSService`). Chạm hàng = chọn giọng qua
///   `TTSManager.selectVttsVoice` — trình đọc là vtts thì đổi giọng trình đọc, không thì chỉ lưu cho giọng dự phòng (mở
///   từ màn Giọng dự phòng).
/// - Đang tìm thì ẩn hàng nhập file; nhóm không còn giọng khớp thì ẩn cả nhóm.
struct VttsVoicePickerList: View {
    /// Chữ ô tìm (chưa chuẩn hoá).
    let query: String
    /// `true` ⇒ nhúng trong sheet Giọng đọc offline gom (1.3.1397): không `List` riêng,
    /// không hàng nhập file / mục không khớp (sheet gom lo), tiêu đề mục có tiền tố
    /// "vtts", ✓ chỉ khi trình đọc là vtts, chạm giọng = đổi trình + giọng nguyên tử.
    /// Bộ chọn file nhập giọng do sheet gom trình bày qua `handleImportPick` dùng chung.
    var isEmbedded = false

    @ObservedObject private var ttsManager = TTSManager.shared
    /// Giọng đang chọn. `@State` vì chọn cho giọng dự phòng chỉ ghi `UserDefaults` (không quan sát được) ⇒ dấu ✓ phải tự
    /// đổi; đọc lại mỗi lần danh sách hiện (bài học 1.3.456).
    @State private var selected = VttsVoice.resolve(TTSManager.storedVttsVoice)
    @State private var pendingDeletion: VttsVoice?
    @State private var isShowingFileImporter = false
    @State private var isImporting = false

    private var repository: VttsImportedVoiceRepository { .shared }
    private var downloads: VttsVoiceDownloadRepository { .shared }
    private var preview: TTSVoicePreviewPlayer { .shared }

    var body: some View {
        Group {
            if isEmbedded {
                sections
            } else {
                ZStack {
                    List {
                        Group { sections }
                            .glassSheetRows()
                    }
                    if isImporting {
                        Color.black.opacity(0.3)
                            .ignoresSafeArea()
                        ProgressView("Đang nhập giọng...")
                            .padding(20)
                            .background(.ultraThinMaterial)
                            .cornerRadius(12)
                    }
                }
            }
        }
        .background {
            if !isEmbedded {
                DocumentPickerPresenter(
                    isPresented: $isShowingFileImporter,
                    allowedContentTypes: [.data],
                    allowsMultipleSelection: false,
                    onPick: { urls in
                        isShowingFileImporter = false
                        Self.handleImportPick(urls, isImporting: $isImporting)
                    },
                    onCancel: nil
                )
            }
        }
        .onAppear {
            selected = ttsManager.vttsDisplayedVoice()
            repository.reload()
            downloads.reload()
        }
        .ttsVoiceDeleteConfirmation(
            name: pendingDeletion?.displayName ?? "",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            message: pendingDeletion?.isImported == false
                ? "Xoá file giọng tải thêm khỏi máy. Giọng đóng sẵn và giọng tự nhập vẫn giữ; "
                    + "tải lại bằng nút ⬇ của giọng."
                : "Giọng tự nhập — xoá file khỏi máy, muốn dùng lại phải nhập file lần nữa.",
            onDelete: { commitDeletion() }
        )
    }

    /// Các mục giọng — thân của `List` riêng (sheet vtts) hoặc nhúng thẳng vào
    /// `List` của sheet gom.
    @ViewBuilder
    private var sections: some View {
        let normalized = VoiceNameSearch.normalize(query)
        let bundled = VttsVoice.bundled.filter { VoiceNameSearch.matches($0.displayName, normalizedQuery: normalized) }
        let downloadable = VttsVoice.downloadable.filter {
            VoiceNameSearch.matches($0.displayName, normalizedQuery: normalized)
        }
        let mine = repository.entries.filter {
            VoiceNameSearch.matches($0.voice.displayName, normalizedQuery: normalized)
        }
        if normalized.isEmpty, !isEmbedded {
            importEntryRow
        }
        if !bundled.isEmpty {
            Section {
                ForEach(bundled) { voice in
                    row(voice, detail: voice.rowDetail,
                        deleteState: .locked(reason: "giọng đóng sẵn trong app", showsButton: false))
                }
            } header: { Text(sectionTitle("Có sẵn trong app")) }
        }
        if !downloadable.isEmpty {
            Section {
                ForEach(downloadable) { voice in downloadableRow(voice) }
            } header: { Text(sectionTitle("Tải thêm")) }
        }
        if !mine.isEmpty {
            Section {
                ForEach(mine) { entry in importedRow(entry) }
            } header: { Text(sectionTitle("Giọng của tôi")) }
        }
        if bundled.isEmpty, downloadable.isEmpty, mine.isEmpty, !normalized.isEmpty, !isEmbedded {
            TTSVoiceNoMatchSection(query: query)
        }
    }

    private func sectionTitle(_ title: String) -> String {
        isEmbedded ? "vtts · \(title)" : title
    }

    /// ✓ của hàng: sheet gom chỉ hiện khi trình đọc đang là vtts; sheet riêng (kể cả
    /// mở từ giọng dự phòng) giữ ✓ ở giọng vtts đã lưu như cũ.
    private func isSelected(_ voice: VttsVoice) -> Bool {
        selected.id == voice.id && (!isEmbedded || ttsManager.tool == TTSManager.VttsSettings.tool)
    }

    // MARK: - Hàng

    /// Hàng đầu: "Nhập giọng từ file .vtts" (chữ màu nhấn, chevron) — khuôn hàng "Nhập giọng từ file .onnx" của NghiTTS.
    private var importEntryRow: some View {
        Section {
            Button {
                preview.stop()
                isShowingFileImporter = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36)
                    Text("Nhập giọng từ file .vtts")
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

    private func importedRow(_ entry: VttsImportedVoiceRepository.Entry) -> some View {
        row(
            entry.voice,
            detail: "Tự nhập · " + VttsImportedVoiceRepository.sizeText(entry.bytes),
            deleteState: .enabled { pendingDeletion = entry.voice }
        )
    }

    /// Hàng giọng tải thêm: đã tải ⇒ như hàng giọng có sẵn + 🗑; đang tải ⇒ ■ + tiến độ; chưa tải ⇒ ⬇, thân hàng mờ.
    @ViewBuilder
    private func downloadableRow(_ voice: VttsVoice) -> some View {
        if downloads.isInstalled(id: voice.id) {
            row(voice, detail: voice.rowDetail,
                deleteState: .enabled { pendingDeletion = voice })
        } else {
            let isDownloading = downloads.isDownloading(id: voice.id)
            let fraction = downloads.progress[voice.id] ?? nil
            let deleteState: TTSVoiceDeleteButton.State = isDownloading
                ? .locked(reason: "đang tải")
                : .locked(reason: "chưa tải giọng này")
            TTSVoiceListRow(
                name: voice.displayName,
                detail: voice.rowDetail,
                progress: isDownloading ? Self.progress(fraction) : nil,
                isReady: false,
                isSelected: isSelected(voice),
                primary: isDownloading ? .downloading : .download,
                badge: .light,
                onPrimary: { isDownloading ? downloads.cancel(voice) : startDownload(voice) },
                onSelect: {},
                deleteState: deleteState
            )
            .contextMenu { TTSVoiceDeleteButton.MenuItem(state: deleteState) }
        }
    }

    private static func progress(_ fraction: Double?) -> TTSVoiceListRow.Progress {
        guard let fraction else { return TTSVoiceListRow.Progress(text: "Đang tải…", fraction: nil) }
        return TTSVoiceListRow.Progress(text: "Đang tải… \(Int((fraction * 100).rounded()))%", fraction: fraction)
    }

    private func row(
        _ voice: VttsVoice, detail: String, deleteState: TTSVoiceDeleteButton.State
    ) -> some View {
        let key = Self.previewKey(voice)
        return TTSVoiceListRow(
            name: voice.displayName,
            detail: detail,
            isReady: true,
            isSelected: isSelected(voice),
            primary: preview.isActive(key) ? .stop : .play,
            badge: .light,
            onPrimary: { TTSVoicePreviewToggle.toggle(key: key, request: .vtts(voiceId: voice.id)) },
            onSelect: { select(voice) },
            deleteState: deleteState
        )
        .contextMenu { TTSVoiceDeleteButton.MenuItem(state: deleteState) }
    }

    private static func previewKey(_ voice: VttsVoice) -> String {
        "vtts:\(voice.id)"
    }

    // MARK: - Hành động

    private func select(_ voice: VttsVoice) {
        // Sheet gom: giọng đã lưu mà trình đọc chưa phải vtts thì chạm vẫn phải đổi trình.
        let switchesTool = isEmbedded && ttsManager.tool != TTSManager.VttsSettings.tool
        guard selected.id != voice.id || switchesTool else { return }
        selected = voice
        if switchesTool {
            ttsManager.selectOfflineVoice(tool: TTSManager.VttsSettings.tool) {
                ttsManager.selectVttsVoice(voice)
            }
        } else {
            ttsManager.selectVttsVoice(voice)
        }
    }

    private func commitDeletion() {
        guard let voice = pendingDeletion else { return }
        pendingDeletion = nil
        if preview.isActive(Self.previewKey(voice)) { preview.stop() }
        do {
            if voice.isImported {
                try repository.delete(voice)
            } else {
                try downloads.delete(voice)
            }
            selected = ttsManager.vttsDisplayedVoice()
            TTSVoiceDeleteButton.toastDeleted(voice.displayName)
        } catch {
            TTSVoiceDeleteButton.toastDeleteFailed(voice.displayName, error)
        }
    }

    /// Tải giọng; xong thì báo toast (huỷ ⇒ không báo). Giọng đang chọn mà chưa tải (máy từng chọn Ngọc Huyền khi giọng
    /// này còn đóng trong app) ⇒ tải xong là đọc được ngay, không cần chọn lại.
    private func startDownload(_ voice: VttsVoice) {
        preview.stop()
        Task { @MainActor in
            switch await downloads.download(voice) {
            case .success:
                ToastManager.shared.show(message: "Đã tải giọng \(voice.displayName).", type: .success)
            case .failure(let error):
                guard !(error is CancellationError) else { return }
                ToastManager.shared.show(
                    message: "Lỗi tải giọng \(voice.displayName): \(error.localizedDescription)", type: .error
                )
            }
        }
    }

    /// Xử lý file người dùng chọn để nhập giọng vtts — dùng chung sheet riêng và
    /// sheet gom (sheet gom trình bày bộ chọn file ở thân chính rồi gọi vào đây).
    static func handleImportPick(_ urls: [URL], isImporting: Binding<Bool>) {
        guard let url = urls.first else { return }
        isImporting.wrappedValue = true
        Task { @MainActor in
            let outcome = await VttsImportedVoiceRepository.shared.importVoice(from: url)
            isImporting.wrappedValue = false
            switch outcome {
            case .success(let voice):
                ToastManager.shared.show(message: "Đã nhập giọng \(voice.displayName).", type: .success)
            case .failure(let error):
                ToastManager.shared.show(message: error.localizedDescription, type: .error)
            }
        }
    }
}
