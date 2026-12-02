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
/// **Sheet đo trước** (1.3.1199, `.glassPremeasuredSheet`): thân là `VStack` các ô, nút Lưu (`Menu`) ở `GlassSheetTitleBar`;
/// hàng "Gợi ý phiên âm" **cao cố định** (đang dựng / chưa có / dải chip) ⇒ gợi ý nạp sau khi mở không làm sheet đổi cao.
struct AddWordSheet: View {
    /// Chế độ mở sheet — quyết định **cách dựng gợi ý phiên âm**, KHÔNG còn quyết định nút Lưu.
    ///
    /// `chooseAtSave` = mở từ **Reader** (không có từ điển đích sẵn). Hai case còn lại là màn sửa từ điển
    /// của từng engine. Từ 1.3.469 nút Lưu là `Menu` **3 mục** ở **mọi** chế độ, nên `Target` **không**
    /// còn được truyền ra `onAdd` — đích ghi nằm ở `PhoneticDictionaryWriter.Destination`.
    enum Target: Equatable {
        case nghiTTS
        case vieNeu
        /// Màn từ điển phiên âm vtts (1.3.1041).
        case vtts
        case chooseAtSave
    }

    /// Mục đang chờ xác nhận xoá — nhấn giữ chip `NGI`/`VIE` rồi chọn "Xoá".
    ///
    /// Giữ cả `text` (cách đọc) để gỡ **đúng** chip khỏi danh sách sau khi xoá, và `lookupKey` để gọi đúng
    /// API xoá của store (khoá **đã chuẩn hoá**, không phải chuỗi người dùng gõ).
    private struct PendingDeletion: Equatable {
        let origin: TTSPhoneticSuggestion.Origin
        let text: String
        let lookupKey: String
    }

    @Environment(\.dismiss) var dismiss
    @Environment(\.premeasuredSheetActions) private var sheetActions
    @State private var key = ""
    @State private var value = ""
    @State private var validationError: String? = nil
    /// Kết quả dựng gợi ý gần nhất. `body` **chỉ** đọc biến này, không tự tính lại.
    @State private var suggestions: [TTSPhoneticSuggestion] = []
    @State private var isBuildingSuggestions = false
    @State private var suggestionLoadTask: Task<Void, Never>? = nil
    @State private var pendingDeletion: PendingDeletion? = nil

    let onAdd: (String, String, PhoneticDictionaryWriter.Destination) -> Void
    let showSuggestions: Bool
    let target: Target

    init(
        initialKey: String = "",
        showSuggestions: Bool = false,
        target: Target = .nghiTTS,
        onAdd: @escaping (String, String, PhoneticDictionaryWriter.Destination) -> Void
    ) {
        self.onAdd = onAdd
        self.showSuggestions = showSuggestions
        self.target = target
        _key = State(initialValue: initialKey)
        _value = State(initialValue: "")
    }

    private var trimmedKey: String {
        key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedKey.isEmpty && !value.trimmed.isEmpty && validationError == nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Thêm từ mới") {
                // 4 mục ở **mọi** chế độ mở sheet: đích cố định của màn gọi chỉ là gợi ý, không phải ràng buộc — người
                // dùng vẫn có thể lưu sang từ điển của engine khác, hoặc cả ba (1.3.1041: + vtts).
                Menu("Lưu") {
                    Button("Lưu vào NghiTTS") { save(.nghiTTS) }
                    Button("Lưu vào VieNeu-TTS") { save(.vieNeu) }
                    Button("Lưu vào vtts") { save(.vtts) }
                    Button("Lưu tất cả") { save(.all) }
                }
                .headerTextButton()
                .disabled(!canSave)
            }
            GlassSheetSection("Thông tin từ mới") {
                TextField("Từ gốc (tiếng Anh/Nhật, e.g. apple)", text: $key)
                    .textInputAutocapitalization(.never)
                    .onChange(of: key) { _, newValue in
                        validateKey(newValue)
                        scheduleSuggestionLoad()
                    }
                    .glassSheetCell()
                TextField("Phiên âm tiếng Việt (e.g. ép pô)", text: $value)
                    .glassSheetCell()
            }
            if showSuggestions {
                suggestionSection
            }
            if let validationError = validationError {
                Text(validationError)
                    .foregroundColor(.red)
                    .font(.caption)
                    .glassSheetCell()
            }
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
                Button("Xoá \"\(pending.lookupKey)\" khỏi \(dictionaryName(pending.origin))", role: .destructive) {
                    deleteEntry(pending)
                }
            }
            Button("Huỷ", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("Mục sẽ bị xoá khỏi từ điển phiên âm và **không** khôi phục được.")
        }
    }

    /// Chiều cao hàng gợi ý — cố định cho mọi trạng thái (chip subheadline + lề 6 + chỗ badge nhô lên).
    private static let suggestionRowHeight: CGFloat = 40

    private var suggestionSection: some View {
        GlassSheetSection("Gợi ý phiên âm") {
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
            .glassSheetCell()
        }
    }

    @ViewBuilder
    private func suggestionChip(_ suggestion: TTSPhoneticSuggestion) -> some View {
        let chip = Button(action: {
            value = suggestion.text
        }) {
            Text(suggestion.text)
                .font(.subheadline)
                .foregroundColor(suggestion.isPipelineChoice ? .primary : .secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.secondary.opacity(0.1))
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(
                        suggestion.isPipelineChoice
                            ? suggestion.origin.tint.opacity(0.5)
                            : Color.gray.opacity(0.3),
                        lineWidth: suggestion.isPipelineChoice ? 1.5 : 1
                    )
                )
                // Badge nguồn ở góc trên phải như chip nghĩa của panel Dịch (1.3.619); trước đây nằm trong chip.
                .overlay(alignment: .topTrailing) {
                    ChipCornerBadge(text: suggestion.origin.badge, foreground: .black, background: suggestion.origin.tint)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(suggestion.text). \(suggestion.origin.explanation)")

        // Nhấn giữ chỉ có tác dụng với chip **có trong từ điển**. Chip JP/EN là kết quả phiên âm tự động,
        // không nằm trong từ điển nào nên không có gì để xoá — gắn menu vào chúng chỉ gây hiểu nhầm.
        if suggestion.origin.isDictionaryEntry {
            chip.contextMenu {
                Button(role: .destructive) {
                    pendingDeletion = PendingDeletion(
                        origin: suggestion.origin,
                        text: suggestion.text,
                        // vtts giữ dấu trong khoá ⇒ khoá của chính từ điển đó, không phải khoá gấp dấu.
                        lookupKey: suggestion.origin == .vttsLibrary
                            ? VttsPhoneticDictionary.normalizedKey(trimmedKey)
                            : TTSPhoneticSuggestionBuilder.normalizedKey(trimmedKey)
                    )
                } label: {
                    Label("Xoá khỏi \(dictionaryName(suggestion.origin))", systemImage: "trash")
                }
            }
        } else {
            chip
        }
    }

    private func validateKey(_ text: String) {
        // `-` / `.` kẹp giữa hai chữ / số được nhận (`Kamar-Taj`, `S.H.I.E.L.D`) — cùng bộ tách token với lúc đọc.
        validationError = TTSPhoneticKeyValidator.error(for: text)
    }

    /// Một task cho một lượt: tra từ điển (actor) rồi dựng gợi ý (espeak, đồng bộ) — **cả hai** đều nằm
    /// ngoài main thread. `Task.detached` chứ không phải `Task`: `Task` thừa hưởng actor của chỗ tạo
    /// (`@MainActor`) nên vẫn chạy espeak trên main thread, đúng thứ đang phải chữa.
    private func scheduleSuggestionLoad(immediately: Bool = false) {
        guard showSuggestions else { return }
        suggestionLoadTask?.cancel()

        // Tra bằng khoá **đã gấp dấu phụ**, giống `transliterateToken` lúc đọc; hạ chữ thường một mình
        // là chưa đủ nên trước đây khoá có dấu không bao giờ khớp.
        let word = trimmedKey
        guard !word.isEmpty else {
            suggestions = []
            isBuildingSuggestions = false
            suggestionLoadTask = nil
            return
        }

        isBuildingSuggestions = true
        suggestionLoadTask = Task { @MainActor in
            if !immediately {
                try? await Task.sleep(nanoseconds: 300_000_000)
            }
            guard !Task.isCancelled else { return }

            let lookupKey = TTSPhoneticSuggestionBuilder.normalizedKey(word)
            let hits = await Self.libraryHits(for: lookupKey, rawWord: word)
            guard !Task.isCancelled else { return }

            // Tách thành hai `String?` rời thay vì truyền cả tuple: closure của `Task.detached` là
            // `@Sendable`, và hai `String?` là kiểu Sendable chắc chắn — không phụ thuộc việc compiler có
            // chấp nhận tuple ở vị trí capture hay không.
            let nghiTTSHit = hits.nghiTTS
            let vieNeuHit = hits.vieNeu
            let vttsHit = hits.vtts

            // Đích VieNeu **không** có nhánh tiếng Anh/IPA ⇒ bỏ hẳn chip EN (và bỏ luôn lượt espeak).
            let includeEnglish = target != .vieNeu
            let built = await Task.detached(priority: .userInitiated) {
                TTSPhoneticSuggestionBuilder.suggestions(
                    for: word,
                    nghiTTSHit: nghiTTSHit,
                    vieNeuHit: vieNeuHit,
                    vttsHit: vttsHit,
                    includeEnglish: includeEnglish
                )
            }.value
            guard !Task.isCancelled else { return }

            suggestions = built
            isBuildingSuggestions = false
        }
    }

    private func save(_ destination: PhoneticDictionaryWriter.Destination) {
        onAdd(key, value, destination)
        if sheetActions.isPremeasured { sheetActions.dismiss() } else { dismiss() }
    }

    /// Tra **cả ba** từ điển phiên âm (vtts từ 1.3.1041), **không** phụ thuộc `target`. vtts giữ dấu trong khoá nên tra
    /// bằng chữ gốc (`rawWord`), hai từ điển kia bằng khoá gấp dấu.
    ///
    /// Từ 1.3.462 chip gợi ý hiện cả `NGI` lẫn `VIE` để người dùng thấy mục đã có ở đâu — hai từ điển độc
    /// lập, cùng một cách đọc vẫn là hai chip (chốt 2026-10-01). Trước đây chỉ tra từ điển của đích nên mở
    /// từ màn NghiTTS thì không bao giờ thấy mục đã có bên VieNeu (và ngược lại).
    private static func libraryHits(
        for lookupKey: String,
        rawWord: String
    ) async -> (nghiTTS: String?, vieNeu: String?, vtts: String?) {
        guard !lookupKey.isEmpty else { return (nil, nil, nil) }
        let nghiTTS = await TextPreprocessor.shared.lookupWord(lookupKey)
        let vieNeu = await VieNeuJapaneseDictionary.shared.lookup(lookupKey)
        let vtts = await VttsPhoneticDictionary.shared.lookup(rawWord)
        return (nghiTTS, vieNeu, vtts)
    }

    /// Xoá mục khỏi **đúng** từ điển mà chip trỏ tới, rồi gỡ chip đó khỏi danh sách.
    ///
    /// Gỡ chip **sau khi** xoá thành công: xoá lỗi mà chip đã biến mất thì người dùng tưởng đã xong.
    /// Không dựng lại cả danh sách gợi ý sau khi xoá — phần còn lại không đổi, dựng lại chỉ tốn thêm một
    /// lượt `EspeakPhonemizer` (hàm C giữ `NSLock` dùng chung với đường tổng hợp).
    private func deleteEntry(_ pending: PendingDeletion) {
        pendingDeletion = nil
        Task {
            do {
                switch pending.origin {
                case .nghiTTSLibrary:
                    try await TextPreprocessor.shared.deleteWord(key: pending.lookupKey)
                case .vieNeuLibrary:
                    try await VieNeuJapaneseDictionary.shared.delete(key: pending.lookupKey)
                case .vttsLibrary:
                    try await VttsPhoneticDictionary.shared.delete(key: pending.lookupKey)
                case .japanese, .englishIPA, .englishRule:
                    return
                }
                suggestions.removeAll { $0.origin == pending.origin && $0.text == pending.text }
                ToastManager.shared.show(
                    message: "Đã xoá \"\(pending.lookupKey)\" khỏi \(dictionaryName(pending.origin))",
                    type: .success
                )
            } catch {
                ToastManager.shared.show(message: "Xoá thất bại: \(error.localizedDescription)", type: .error)
            }
        }
    }

    /// Tên hiển thị của từ điển theo nguồn chip — dùng cho nhãn menu xoá và toast.
    private func dictionaryName(_ origin: TTSPhoneticSuggestion.Origin) -> String {
        switch origin {
        case .nghiTTSLibrary: return "từ điển NghiTTS"
        case .vieNeuLibrary: return "từ điển VieNeu-TTS"
        case .vttsLibrary: return "từ điển vtts"
        case .japanese, .englishIPA, .englishRule: return "từ điển"
        }
    }
}
