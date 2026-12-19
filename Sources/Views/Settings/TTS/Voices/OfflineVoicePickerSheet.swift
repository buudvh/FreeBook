import SwiftUI
import UniformTypeIdentifiers

/// **Sheet Giọng đọc offline gom** (1.3.1397, phương án C anh Bửu duyệt 19/12/2026):
/// mọi giọng offline (NghiTTS, VieNeu Nano/Turbo, vtts, ViPocket, DongLao) trong một
/// sheet kính như sheet cũ, không phải chọn trình trước. Hai menu thả xuống nhỏ
/// "Loại: …" và "Cỡ: …" luôn hiện giá trị đang chọn; lọc kết hợp ô tìm bỏ dấu.
/// Hàng "Thêm giọng" bấm xổ Nhân bản giọng đọc (VieNeu / DongLao) / Nhập giọng Nghi /
/// Nhập giọng vtts — đang tìm thì ẩn như hàng thêm giọng cũ.
///
/// Chỉ thay UI picker: mỗi trình trả khối mục giọng của nó (`isEmbedded`) với nguyên
/// hàng / badge / nghe thử / tải / xoá / đổi tên / menu của sheet cũ; chạm giọng của
/// trình khác thì đổi trình + giọng nguyên tử (`selectOfflineVoice`, VieNeu qua
/// `selectVieNeuVoice`). Loại/cỡ lấy từ `OfflineTTSRegistry` nên trình mới tự xuất
/// hiện trong menu lọc. Siri / tiện ích online giữ đường cũ.
struct OfflineVoicePickerSheet: View {
    @ObservedObject private var ttsManager = TTSManager.shared
    @State private var query = ""
    /// Loại model đang lọc (`OfflineTTSRegistry.PickerKind.id`); `nil` = Tất cả.
    @State private var typeFilter: String?
    /// Mức cỡ đang lọc; `nil` = Tất cả.
    @State private var sizeFilter: OfflineTTSRegistry.SizeClass?
    @State private var isVieNeuClonePresented = false
    @State private var isDongLaoClonePresented = false
    @State private var isShowingNghiImporter = false
    @State private var isShowingVttsImporter = false
    @State private var isImporting = false
    /// Tăng sau khi nhân bản DongLao ⇒ khối DongLao đọc lại giọng clone + giọng chọn.
    @State private var dongLaoRefreshToken = 0
    /// Tên giọng clone DongLao để tính "có giọng khớp" mà không đọc đĩa mỗi lượt vẽ.
    @State private var dongLaoCloneNames: [String] = []

    private var preview: TTSVoicePreviewPlayer { .shared }
    private var vieNeuPreview: VieNeuVoicePreviewPlayer { .shared }

    /// Các loại model qua được cả hai bộ lọc, theo thứ tự đăng ký.
    private var visibleKinds: [OfflineTTSRegistry.PickerKind] {
        OfflineTTSRegistry.pickerKinds.filter { kind in
            (typeFilter == nil || kind.id == typeFilter)
                && (sizeFilter == nil || kind.sizeClass == sizeFilter)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterBar
                ZStack {
                    List {
                        Group {
                            if VoiceNameSearch.normalize(query).isEmpty {
                                addVoiceSection
                            }
                            ForEach(visibleKinds) { kind in
                                kindSections(kind)
                            }
                            if !hasAnyMatch {
                                emptySection
                            }
                        }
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
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm theo tên giọng")
            .pageTitle("Giọng đọc", help: Self.helpText)
        }
        .background {
            // Bộ chọn file gắn ở thân chính của sheet, không gắn trong hàng `List`
            // (anchor VC nhúng vào cell gây lỗi trình bày — xem QuickTranslationRuleIOMenu).
            DocumentPickerPresenter(
                isPresented: $isShowingNghiImporter,
                allowedContentTypes: [UTType(filenameExtension: "onnx") ?? .data, .json],
                allowsMultipleSelection: true,
                onPick: { urls in
                    isShowingNghiImporter = false
                    NghiVoicePickerList.handleImportPick(urls, isImporting: $isImporting)
                },
                onCancel: nil
            )
            DocumentPickerPresenter(
                isPresented: $isShowingVttsImporter,
                allowedContentTypes: [.data],
                allowsMultipleSelection: false,
                onPick: { urls in
                    isShowingVttsImporter = false
                    VttsVoicePickerList.handleImportPick(urls, isImporting: $isImporting)
                },
                onCancel: nil
            )
        }
        .glassPremeasuredSheet(isPresented: $isVieNeuClonePresented, key: "Nhân bản giọng", onDismiss: {
            VieNeuVoiceDirectory.shared.reload()
            // Nhân bản xong giọng nằm ở model đang đọc — lọc về đúng loại đó để thấy nó.
            typeFilter = VieNeuModelChoice.current == .turbo ? "vieneu-turbo" : "vieneu-nano"
            sizeFilter = nil
        }) {
            VieNeuVoiceCloneSheet(target: VieNeuModelChoice.current == .turbo ? .turbo : .nano)
        }
        .glassPremeasuredSheet(isPresented: $isDongLaoClonePresented, key: "Nhân bản giọng DongLao") {
            DongLaoVoiceCloneSheet { voice in
                dongLaoCloneNames = DongLaoClonedVoiceStore.voices().map(\.name)
                dongLaoRefreshToken += 1
                ttsManager.selectOfflineVoice(tool: DongLaoModelStore.tool) {
                    ttsManager.selectDongLaoVoice(voice)
                }
            }
        }
        .onAppear {
            NghiVoiceDirectory.shared.reload()
            VieNeuVoiceDirectory.shared.reload()
            VieNeuCoreMLAccelerator.shared.refresh()
            VttsImportedVoiceRepository.shared.reload()
            VttsVoiceDownloadRepository.shared.reload()
            DongLaoCoreMLRoute.shared.refreshStatus()
            dongLaoCloneNames = DongLaoClonedVoiceStore.voices().map(\.name)
        }
        .onDisappear {
            preview.finishSession()
            vieNeuPreview.finishSession()
        }
        .onChange(of: preview.failureToken) { _, _ in
            ToastManager.shared.show(message: preview.failureMessage, type: .error)
        }
        .onChange(of: vieNeuPreview.failureToken) { _, _ in
            ToastManager.shared.show(message: vieNeuPreview.failureMessage, type: .error)
        }
    }

    private static let helpText: [LocalizedStringKey] = [
        "Mọi giọng chạy trên máy trong một danh sách: NghiTTS, VieNeu Nano/Turbo, vtts, ViPocket, DongLao. Lọc theo loại model và cỡ model, tìm theo tên không cần gõ dấu.",
        "Chạm một giọng đã tải là trình đọc chuyển sang trình của giọng đó. Giọng chưa tải có nút ⬇ để tải; xoá, đổi tên, nghe thử như sheet chọn giọng từng trình trước đây.",
        "Thêm giọng: nhân bản giọng VieNeu/DongLao, nhập giọng Nghi (.onnx + .json) hoặc giọng vtts (.vtts). Siri và tiện ích online chọn ở menu Trình đọc như cũ."
    ]

    // MARK: - Lọc loại / cỡ (phương án C)

    private var filterBar: some View {
        HStack(spacing: 8) {
            typeFilterMenu
            sizeFilterMenu
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private var typeFilterTitle: String {
        guard let typeFilter,
              let kind = OfflineTTSRegistry.pickerKinds.first(where: { $0.id == typeFilter })
        else { return "Tất cả" }
        return kind.title
    }

    private var typeFilterMenu: some View {
        Menu {
            Button {
                typeFilter = nil
            } label: {
                filterItemLabel("Tất cả", isSelected: typeFilter == nil)
            }
            ForEach(OfflineTTSRegistry.pickerKinds) { kind in
                Button {
                    typeFilter = kind.id
                } label: {
                    filterItemLabel(
                        kind.sizeMB.map { "\(kind.title) · \($0) MB" } ?? "\(kind.title) · có sẵn",
                        isSelected: typeFilter == kind.id
                    )
                }
            }
        } label: {
            filterMenuLabel("Loại: \(typeFilterTitle)", isActive: typeFilter != nil)
        }
        .accessibilityLabel("Lọc theo loại model, đang chọn \(typeFilterTitle)")
    }

    private var sizeFilterMenu: some View {
        Menu {
            Button {
                sizeFilter = nil
            } label: {
                filterItemLabel("Tất cả", isSelected: sizeFilter == nil)
            }
            ForEach(OfflineTTSRegistry.SizeClass.allCases) { sizeClass in
                Button {
                    sizeFilter = sizeClass
                } label: {
                    filterItemLabel(sizeClass.menuTitle, isSelected: sizeFilter == sizeClass)
                }
            }
        } label: {
            filterMenuLabel("Cỡ: \(sizeFilter?.shortTitle ?? "Tất cả")", isActive: sizeFilter != nil)
        }
        .accessibilityLabel("Lọc theo cỡ model, đang chọn \(sizeFilter?.shortTitle ?? "Tất cả")")
    }

    @ViewBuilder
    private func filterItemLabel(_ title: String, isSelected: Bool) -> some View {
        if isSelected {
            Label(title, systemImage: "checkmark")
        } else {
            Text(title)
        }
    }

    /// Nút menu lọc kiểu chip sheet cũ; luôn hiện giá trị đang chọn + chevron.
    private func filterMenuLabel(_ title: String, isActive: Bool) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.subheadline)
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 36)
        .foregroundColor(isActive ? .accentColor : .primary)
        .background(isActive ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.08))
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(isActive ? Color.accentColor.opacity(0.6) : Color.white.opacity(0.12), lineWidth: 1)
        )
        .contentShape(Capsule())
    }

    // MARK: - Thêm giọng

    /// Hàng "Thêm giọng" bấm xổ: nhân bản (chọn đích VieNeu / DongLao), nhập Nghi,
    /// nhập vtts. Chọn xong lọc về đúng loại đó để giọng mới hiện ngay.
    private var addVoiceSection: some View {
        Section {
            Menu {
                Menu("Nhân bản giọng đọc") {
                    Button("VieNeu") {
                        stopPreviews()
                        isVieNeuClonePresented = true
                    }
                    Button("DongLao") {
                        stopPreviews()
                        typeFilter = DongLaoModelStore.tool
                        sizeFilter = nil
                        isDongLaoClonePresented = true
                    }
                }
                Button("Nhập giọng Nghi") {
                    stopPreviews()
                    typeFilter = "nghitts"
                    sizeFilter = nil
                    isShowingNghiImporter = true
                }
                Button("Nhập giọng vtts") {
                    stopPreviews()
                    typeFilter = TTSManager.VttsSettings.tool
                    sizeFilter = nil
                    isShowingVttsImporter = true
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36)
                    Text("Thêm giọng")
                        .font(.body)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .foregroundColor(.accentColor)
                .contentShape(Rectangle())
            }
        }
    }

    private func stopPreviews() {
        preview.stop()
        vieNeuPreview.stop()
    }

    // MARK: - Khối mục theo loại

    /// Adapter từng trình: khối mục giọng của sheet cũ, logic hàng giữ nguyên. Trình
    /// mới tự có trong menu lọc qua registry; thêm một nhánh ở đây cho khối mục.
    @ViewBuilder
    private func kindSections(_ kind: OfflineTTSRegistry.PickerKind) -> some View {
        switch kind.id {
        case "nghitts":
            NghiVoicePickerList(query: query, isEmbedded: true)
        case "vieneu-nano":
            VieNeuVoicePickerSections(
                model: .nano, query: query, isEmbedded: true,
                onCopyLaunched: { switchTypeFilter(to: $0) }
            )
        case "vieneu-turbo":
            VieNeuVoicePickerSections(
                model: .turbo, query: query, isEmbedded: true,
                onCopyLaunched: { switchTypeFilter(to: $0) }
            )
        case TTSManager.VttsSettings.tool:
            VttsVoicePickerList(query: query, isEmbedded: true)
        case TTSManager.ViPocketSettings.tool:
            ViPocketVoicePickerList(query: query, isEmbedded: true)
        case TTSManager.DongLaoSettings.tool:
            DongLaoVoicePickerList(query: query, isEmbedded: true, refreshToken: dongLaoRefreshToken)
        default:
            EmptyView()
        }
    }

    /// Nhân bản chéo VieNeu bắt đầu ⇒ lọc sang loại đích để thấy hàng tiến độ.
    private func switchTypeFilter(to model: VieNeuModelChoice) {
        typeFilter = model == .turbo ? "vieneu-turbo" : "vieneu-nano"
        sizeFilter = nil
    }

    // MARK: - Rỗng

    /// Còn giọng nào khớp tìm + lọc không — tính từ cùng nguồn dữ liệu các khối mục
    /// đang hiện, để hiện hướng dẫn bỏ lọc thay cho mục "không khớp" của từng trình.
    private var hasAnyMatch: Bool {
        let normalized = VoiceNameSearch.normalize(query)
        return visibleKinds.contains { kind in
            voiceNames(of: kind).contains { VoiceNameSearch.matches($0, normalizedQuery: normalized) }
        }
    }

    private func voiceNames(of kind: OfflineTTSRegistry.PickerKind) -> [String] {
        switch kind.id {
        case "nghitts":
            let directory = NghiVoiceDirectory.shared
            return (directory.featured + directory.others + directory.mine).map(\.name)
        case "vieneu-nano":
            let directory = VieNeuVoiceDirectory.shared
            return (directory.nanoMine + directory.nanoPresets).map(\.name)
                + directory.turboWithoutNano.map(\.name)
        case "vieneu-turbo":
            let directory = VieNeuVoiceDirectory.shared
            return (directory.turboMine + directory.turboFeatured + directory.turboOthers).map(\.name)
                + directory.nanoWithoutTurbo.map(\.name)
        case TTSManager.VttsSettings.tool:
            return (VttsVoice.bundled + VttsVoice.downloadable).map(\.displayName)
                + VttsImportedVoiceRepository.shared.entries.map(\.voice.displayName)
        case TTSManager.ViPocketSettings.tool:
            return [ViPocketModelStore.voiceName]
        case TTSManager.DongLaoSettings.tool:
            return DongLaoVoiceCatalog.voices.map(\.name) + dongLaoCloneNames
        default:
            return []
        }
    }

    private var emptySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text(emptyMessage)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                Button("Bỏ lọc") {
                    query = ""
                    typeFilter = nil
                    sizeFilter = nil
                }
                .font(.subheadline.weight(.semibold))
            }
        }
    }

    private var emptyMessage: String {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            return "Không có loại model nào khớp bộ lọc hiện tại. Bỏ lọc để xem mọi giọng offline."
        }
        return "Không có giọng nào tên “\(trimmed)” khớp bộ lọc hiện tại. Bỏ lọc để xem mọi giọng offline."
    }
}

extension View {
    /// Trình bày sheet Giọng đọc offline gom (kính, vuốt xuống đóng) — Cài đặt TTS gắn
    /// ở gốc `Form` khi trình đọc là một trình offline.
    func offlineVoicePickerSheet(isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            Group {
                OfflineVoicePickerSheet()
                    .presentationDragIndicator(.visible)
            }
            .appGlassSheet()
        }
    }
}
