import SwiftUI

/// Sheet **thêm một mục từ điển phiên âm** (từ gốc → cách đọc tiếng Việt). Mở từ màn từ điển TTS và từ
/// menu bôi đen của Reader.
///
/// Gợi ý phiên âm được dựng **ngoài main thread**. Trước 1.3.336 `suggestions` là computed property đọc
/// ngay trong `body`, mà đường dựng gợi ý gọi `EnglishPhonemeTransliterator` →
/// `EspeakPhonemizer.phonemizeEnglish`: hàm C đồng bộ, giữ **một `NSLock` dùng chung với đường tổng hợp
/// NghiTTS**, và lần gọi đầu còn chạy `espeak_Initialize` (có nhánh dự phòng quét đệ quy bundle). Hệ
/// quả: mở sheet lúc đang nghe TTS là đóng băng UI cho tới khi lượt đọc hiện tại nhả lock, và mỗi lượt
/// vẽ lại lặp đúng việc đó. Nay việc nặng nằm trong `Task.detached`, `body` chỉ đọc `@State`.
///
/// Từ 1.3.462 sheet tra **cả hai** từ điển phiên âm (NghiTTS + VieNeu) chứ không chỉ từ điển của đích, và
/// cho **nhấn giữ chip NGI/VIE để xoá mục** khỏi đúng từ điển đó. Hai từ điển độc lập nên cùng một cách
/// đọc vẫn hiện **hai** chip để người dùng biết mục nằm ở đâu.
///
/// Tách khỏi `TTSDictionaryEditView.swift` cùng lượt: file đó đang **vượt** baseline dòng của
/// `check_architecture.py` và baseline chỉ được phép giảm.
///
/// **Sheet đo trước** (1.3.1199, `.glassPremeasuredSheet`): thân là `VStack` các thẻ; hàng "Gợi ý" **cao cố định** (đang
/// dựng / chưa có / dải chip) ⇒ gợi ý nạp sau khi mở không làm sheet đổi cao. Từ 1.3.1210 bố cục thẻ kiểu panel Dịch, nút
/// "Lưu" ở hàng cuối mở popup chọn từ điển (xem `body`).
struct AddWordSheet: View {
    /// Chế độ mở sheet — quyết định **cách dựng gợi ý phiên âm**, KHÔNG còn quyết định nút Lưu.
    ///
    /// `chooseAtSave` = mở từ **Reader** (không có từ điển đích sẵn ⇒ popup Lưu tích sẵn từ điển của trình đọc đang chọn).
    /// Các case còn lại là màn sửa từ điển của từng trình đọc (popup tích sẵn từ điển đó). Popup Lưu có **mọi** từ điển ở
    /// mọi chế độ, chọn nhiều được (1.3.1211) — đích ghi ra `onAdd` là `Set<PhoneticDictionaryWriter.Target>`.
    enum Target: Equatable {
        case nghiTTS
        case vieNeu
        /// Màn từ điển phiên âm vtts (1.3.1041).
        case vtts
        /// Màn từ điển phiên âm ViPocket.
        case viPocket
        /// Màn từ điển phiên âm VietTiny.
        case vietTiny
        /// Màn từ điển phiên âm DongLao.
        case dongLao
        /// Màn từ điển phiên âm riêng của Siri / một TTS tiện ích (1.3.1211).
        case tool(String)
        case chooseAtSave
    }

    /// Mục đang chờ xác nhận xoá — nhấn giữ chip `NGI`/`VIE` rồi chọn "Xoá".
    ///
    /// Giữ cả `text` (cách đọc) để gỡ **đúng** chip khỏi danh sách sau khi xoá, và `lookupKey` để gọi đúng
    /// API xoá của store (khoá **đã chuẩn hoá**, không phải chuỗi người dùng gõ).
    struct PendingDeletion: Equatable {
        let origin: TTSPhoneticSuggestion.Origin
        let text: String
        let lookupKey: String
        /// Chỉ với `.toolLibrary`: trình đọc có từ điển chứa mục (1.3.1212).
        var tool: String? = nil
    }

    @Environment(\.dismiss) var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @State var key = ""
    @State var value = ""
    @State var validationError: String? = nil
    /// Kết quả dựng gợi ý gần nhất. `body` **chỉ** đọc biến này, không tự tính lại.
    @State var suggestions: [TTSPhoneticSuggestion] = []
    @State var isBuildingSuggestions = false
    @State var suggestionLoadTask: Task<Void, Never>? = nil
    @State var pendingDeletion: PendingDeletion? = nil
    /// Popup chọn từ điển lưu (bấm "Lưu" ở hàng cuối).
    @State private var askingDestination = false

    let onAdd: (String, String, Set<PhoneticDictionaryWriter.Target>) -> Void
    let showSuggestions: Bool
    let target: Target

    init(
        initialKey: String = "",
        showSuggestions: Bool = false,
        target: Target = .nghiTTS,
        onAdd: @escaping (String, String, Set<PhoneticDictionaryWriter.Target>) -> Void
    ) {
        self.onAdd = onAdd
        self.showSuggestions = showSuggestions
        self.target = target
        _key = State(initialValue: initialKey)
        _value = State(initialValue: "")
    }

    var trimmedKey: String {
        key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedKey.isEmpty && !value.trimmed.isEmpty && validationError == nil
    }

    /// Bố cục thẻ theo panel Dịch (1.3.1210, anh Bửu duyệt mockup https://claude.ai/artifact/BbQo8UaMetKkmf6Thyb3o2): thẻ
    /// "Từ gốc", thẻ phiên âm 2 dòng (dán / xoá luôn có mặt), hàng "Gợi ý" cao cố định, **dòng trạng thái giữ chỗ** (lỗi
    /// khoá / nhắc), hàng cuối nút "Lưu" gọn ⇒ popup chọn từ điển kiểu popup nhập file (`saveChoicePopup` — thay `Menu`
    /// "Lưu" 4 mục ở header; anh: "bấm lưu sẽ hiện option lưu", "hiển thị kiểu popup như nhập file"). Không hàng nào chèn
    /// thêm khi thao tác.
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GlassSheetTitleBar("Thêm từ mới") {
                DefinitionCopyButton(text: key, accessibilityLabel: "Chép từ gốc")
            }
            keyCard
            DefinitionTextCard(placeholder: "Phiên âm tiếng Việt (vd ép pô)", text: $value)
            if showSuggestions {
                suggestionRow
            }
            DefinitionStatusLine(
                text: statusText,
                tone: validationError != nil ? .error : .info,
                systemImage: validationError != nil ? nil : ""
            )
            DefinitionFooterBar(title: "Lưu", isEnabled: canSave) { askingDestination = true }
        }
        .glassSheetContentPadding()
        .onAppear {
            // Lượt đầu **không** chờ debounce: khoá đã có sẵn từ cụm bôi đen ở Reader.
            scheduleSuggestionLoad(immediately: true)
        }
        .onDisappear {
            suggestionLoadTask?.cancel()
            suggestionLoadTask = nil
        }
        .confirmationDialog(
            "Xoá khỏi từ điển phiên âm?",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pending = pendingDeletion {
                Button("Xoá \"\(pending.lookupKey)\" khỏi \(dictionaryName(pending.origin, tool: pending.tool))", role: .destructive) {
                    deleteEntry(pending)
                }
            }
            Button("Huỷ", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("Mục sẽ bị xoá khỏi từ điển phiên âm và **không** khôi phục được.")
        }
        // Mọi từ điển phiên âm ở **mọi** chế độ mở sheet, **chọn nhiều** (1.3.1211, anh Bửu: "cho chọn nhiều option"): đích
        // của màn gọi / trình đọc đang dùng chỉ là ô tích sẵn, không phải ràng buộc.
        .saveChoicePopup(
            isPresented: $askingDestination,
            title: "Lưu từ phiên âm",
            message: "\(trimmedKey) ⇒ \(value.trimmed)",
            choices: Self.destinationChoices(),
            initialIDs: [defaultDestinationID]
        ) { ids in
            save(Set(ids.compactMap(Self.destination(for:))))
        }
    }

    // MARK: - Thẻ

    private var keyCard: some View {
        HStack(spacing: 2) {
            Text("Từ gốc")
                .definitionRowLabel()
            TextField("apple, Tanaka…", text: $key)
                .font(.system(size: 17))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onChange(of: key) { _, newValue in
                    validateKey(newValue)
                    scheduleSuggestionLoad()
                }
            Button { key = "" } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary)
                    .frame(width: 32, height: 30)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(key.isEmpty)
            .opacity(key.isEmpty ? 0.35 : 1)
            .accessibilityLabel("Xoá từ gốc")
        }
        .padding(.leading, 11)
        .padding(.trailing, 4)
        .frame(height: 44)
        .definitionCard()
    }

    /// Một câu, giữ chỗ cố định: lỗi khoá (đỏ) > nhắc nhập > tóm tắt "Đọc X thành …".
    private var statusText: String {
        if let validationError { return validationError }
        if trimmedKey.isEmpty { return "Nhập từ gốc (tiếng Anh / Nhật)" }
        if value.trimmed.isEmpty { return showSuggestions ? "Nhập phiên âm, hoặc chạm chip gợi ý" : "Nhập phiên âm tiếng Việt" }
        return "Đọc \(trimmedKey) thành “\(value.trimmed)”"
    }

    // MARK: - Nơi lưu

    private static let toolPrefix = "tool:"

    /// Năm từ điển offline + Siri + mỗi TTS tiện ích đã cài (theo tên).
    private static func destinationChoices() -> [SaveChoicePopup.Choice] {
        var choices: [SaveChoicePopup.Choice] = [
            .init(
                id: toolPrefix + TTSToolPhoneticDictionary.commonTool,
                title: "Tất cả trình đọc",
                detail: "Từ điển chung — mọi trình đọc dùng; từ điển riêng của trình đọc vẫn thắng"
            ),
            .init(id: "nghiTTS", title: "NghiTTS", detail: "Từ điển phiên âm của giọng NghiTTS"),
            .init(id: "vieNeu", title: "VieNeu-TTS", detail: "Từ điển của giọng VieNeu (cả tên Nhật)"),
            .init(id: "vtts", title: "vtts", detail: "Từ điển của giọng vtts"),
            .init(id: "viPocket", title: "ViPocket", detail: "Từ điển của giọng ViPocket"),
            .init(id: "vietTiny", title: "VietTiny", detail: "Từ điển của giọng VietTiny"),
            .init(id: "dongLao", title: "DongLao", detail: "Từ điển của giọng DongLao"),
            .init(id: toolPrefix + TTSJapaneseTransliterationSettings.siriTool, title: "Siri", detail: "Từ điển riêng của Siri")
        ]
        let extensions = ExtensionLibraryRepository.shared.installed
            .filter { $0.type == ExtensionType.tts && TTSToolPhoneticDictionary.supports($0.packageId) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        choices += extensions.map {
            SaveChoicePopup.Choice(id: toolPrefix + $0.packageId, title: $0.name, detail: "Từ điển riêng của TTS tiện ích")
        }
        return choices
    }

    private static func destination(for id: String) -> PhoneticDictionaryWriter.Target? {
        switch id {
        case "nghiTTS": return .nghiTTS
        case "vieNeu": return .vieNeu
        case "vtts": return .vtts
        case "viPocket": return .viPocket
        case "vietTiny": return .vietTiny
        case "dongLao": return .dongLao
        default:
            guard id.hasPrefix(toolPrefix) else { return nil }
            return .tool(String(id.dropFirst(toolPrefix.count)))
        }
    }

    /// Ô tích sẵn: từ điển của màn gọi; mở từ Reader ⇒ từ điển của trình đọc đang chọn ở Cài đặt TTS (anh Bửu chọn
    /// "Trình đọc đang dùng").
    private var defaultDestinationID: String {
        switch target {
        case .nghiTTS: return "nghiTTS"
        case .vieNeu: return "vieNeu"
        case .vtts: return "vtts"
        case .viPocket: return "viPocket"
        case .vietTiny: return "vietTiny"
        case .dongLao: return "dongLao"
        case .tool(let tool): return Self.toolPrefix + tool
        case .chooseAtSave:
            switch TTSManager.shared.tool {
            case TTSJapaneseTransliterationSettings.vieNeuTool: return "vieNeu"
            case TTSJapaneseTransliterationSettings.vttsTool: return "vtts"
            case TTSManager.ViPocketSettings.tool: return "viPocket"
            case TTSManager.VietTinySettings.tool: return "vietTiny"
            case TTSManager.DongLaoSettings.tool: return "dongLao"
            case let tool where TTSToolPhoneticDictionary.supports(tool): return Self.toolPrefix + tool
            default: return "nghiTTS"
            }
        }
    }

    /// Chiều cao hàng gợi ý — cố định cho mọi trạng thái (chip subheadline + lề 6 + chỗ badge nhô lên).
    private static let suggestionRowHeight: CGFloat = 40

    private var suggestionRow: some View {
        HStack(spacing: 8) {
            Text("Gợi ý")
                .definitionRowLabel()
            Group {
                if suggestions.isEmpty {
                    HStack(spacing: 8) {
                        if isBuildingSuggestions {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(isBuildingSuggestions ? "Đang dựng gợi ý…" : "Chưa có gợi ý")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(suggestions) { suggestion in
                                suggestionChip(suggestion)
                            }
                        }
                        // Chừa chỗ cho badge nhô ra góc trên phải chip — ScrollView cắt theo khung của nó.
                        .padding(.top, ChipCornerBadge.inset)
                        .padding(.trailing, ChipCornerBadge.inset)
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: Self.suggestionRowHeight, maxHeight: Self.suggestionRowHeight, alignment: .leading)
        }
    }

    private func save(_ targets: Set<PhoneticDictionaryWriter.Target>) {
        guard !targets.isEmpty else { return }
        onAdd(key, value, targets)
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }
}
