import SwiftUI

/// Chip gợi ý phiên âm của `AddWordSheet` — dựng ngoài main thread, nhấn giữ chip NGI / VIE / VTT / VIP / DLA để xoá mục khỏi đúng từ
/// điển. Tách khỏi `AddWordSheet.swift` ở 1.3.1210 (bố cục thẻ kiểu panel Dịch làm file chính vượt 400 dòng); logic giữ
/// nguyên. Thành viên `internal` vì `private` của Swift chỉ có hiệu lực trong một file.
extension AddWordSheet {
    @ViewBuilder
    func suggestionChip(_ suggestion: TTSPhoneticSuggestion) -> some View {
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
                    ChipCornerBadge(text: suggestion.badge, foreground: .black, background: suggestion.origin.tint)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(suggestion.text). \(suggestion.explanation)")

        // Nhấn giữ chỉ có tác dụng với chip **có trong từ điển**. Chip JP/EN là kết quả phiên âm tự động,
        // không nằm trong từ điển nào nên không có gì để xoá — gắn menu vào chúng chỉ gây hiểu nhầm.
        if suggestion.origin.isDictionaryEntry {
            chip.contextMenu {
                Button(role: .destructive) {
                    pendingDeletion = PendingDeletion(
                        origin: suggestion.origin,
                        text: suggestion.text,
                        // vtts / ViPocket / VietTiny / DongLao / từ điển trình đọc khác giữ cả macron trong khoá ⇒ khoá của chính từ điển đó.
                        lookupKey: suggestion.origin == .dongLaoLibrary
                            ? DongLaoPhoneticDictionary.normalizedKey(trimmedKey)
                            : suggestion.origin == .vietTinyLibrary
                            ? VietTinyPhoneticDictionary.normalizedKey(trimmedKey)
                            : suggestion.origin == .viPocketLibrary
                            ? ViPocketPhoneticDictionary.normalizedKey(trimmedKey)
                            : suggestion.origin == .vttsLibrary || suggestion.origin == .toolLibrary
                                ? VttsPhoneticDictionary.normalizedKey(trimmedKey)
                                : PhoneticDictionaryKey.normalized(trimmedKey),
                        tool: suggestion.tool
                    )
                } label: {
                    Label("Xoá khỏi \(dictionaryName(suggestion.origin, tool: suggestion.tool))", systemImage: "trash")
                }
            }
        } else {
            chip
        }
    }

    func validateKey(_ text: String) {
        // `-` / `.` kẹp giữa hai chữ / số được nhận (`Kamar-Taj`, `S.H.I.E.L.D`) — cùng bộ tách token với lúc đọc.
        validationError = TTSPhoneticKeyValidator.error(for: text)
    }

    /// Một task cho một lượt: tra từ điển (actor) rồi dựng gợi ý (espeak, đồng bộ) — **cả hai** đều nằm
    /// ngoài main thread. `Task.detached` chứ không phải `Task`: `Task` thừa hưởng actor của chỗ tạo
    /// (`@MainActor`) nên vẫn chạy espeak trên main thread, đúng thứ đang phải chữa.
    func scheduleSuggestionLoad(immediately: Bool = false) {
        guard showSuggestions else { return }
        suggestionLoadTask?.cancel()

        // Tra bằng khoá **giữ dấu** (`PhoneticDictionaryKey`, 1.3.1211), giống `transliterateToken` lúc đọc.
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

            let lookupKey = PhoneticDictionaryKey.normalized(word)
            let hits = await Self.libraryHits(for: lookupKey, rawWord: word)
            guard !Task.isCancelled else { return }

            // Tách thành hai `String?` rời thay vì truyền cả tuple: closure của `Task.detached` là
            // `@Sendable`, và hai `String?` là kiểu Sendable chắc chắn — không phụ thuộc việc compiler có
            // chấp nhận tuple ở vị trí capture hay không.
            let nghiTTSHit = hits.nghiTTS
            let vieNeuHit = hits.vieNeu
            let vttsHit = hits.vtts
            let viPocketHit = hits.viPocket
            let vietTinyHit = hits.vietTiny
            let dongLaoHit = hits.dongLao
            let toolHits = hits.tools

            // Đích VieNeu **không** có nhánh tiếng Anh/IPA ⇒ bỏ hẳn chip EN (và bỏ luôn lượt espeak).
            let includeEnglish = target != .vieNeu
            let built = await Task.detached(priority: .userInitiated) {
                TTSPhoneticSuggestionBuilder.suggestions(
                    for: word,
                    nghiTTSHit: nghiTTSHit,
                    vieNeuHit: vieNeuHit,
                    vttsHit: vttsHit,
                    viPocketHit: viPocketHit,
                    vietTinyHit: vietTinyHit,
                    dongLaoHit: dongLaoHit,
                    toolHits: toolHits,
                    includeEnglish: includeEnglish
                )
            }.value
            guard !Task.isCancelled else { return }

            suggestions = built
            isBuildingSuggestions = false
        }
    }

    /// Tra **mọi** từ điển phiên âm (vtts từ 1.3.1041, Siri / TTS tiện ích từ 1.3.1212 — một chip mỗi trình đọc có
    /// mục, ViPocket, VietTiny, DongLao), **không** phụ thuộc `target`. vtts, ViPocket, VietTiny, DongLao và từ điển trình đọc khác tra bằng chữ gốc (`rawWord`, giữ cả macron), hai
    /// từ điển kia bằng khoá `PhoneticDictionaryKey`.
    ///
    /// Từ 1.3.462 chip gợi ý hiện cả `NGI` lẫn `VIE` để người dùng thấy mục đã có ở đâu — hai từ điển độc
    /// lập, cùng một cách đọc vẫn là hai chip (chốt 2026-10-01). Trước đây chỉ tra từ điển của đích nên mở
    /// từ màn NghiTTS thì không bao giờ thấy mục đã có bên VieNeu (và ngược lại).
    static func libraryHits(
        for lookupKey: String,
        rawWord: String
    ) async -> (nghiTTS: String?, vieNeu: String?, vtts: String?, viPocket: String?, vietTiny: String?, dongLao: String?, tools: [TTSToolPhoneticDictionary.Hit]) {
        guard !lookupKey.isEmpty else { return (nil, nil, nil, nil, nil, nil, []) }
        let nghiTTS = await TextPreprocessor.shared.lookupWord(lookupKey)
        let vieNeu = await VieNeuJapaneseDictionary.shared.lookup(lookupKey)
        let vtts = await VttsPhoneticDictionary.shared.lookup(rawWord)
        let viPocket = await ViPocketPhoneticDictionary.shared.lookup(rawWord)
        let vietTiny = await VietTinyPhoneticDictionary.shared.lookup(rawWord)
        let dongLao = await DongLaoPhoneticDictionary.shared.lookup(rawWord)
        let tools = TTSToolPhoneticDictionary.shared.hits(for: rawWord)
        return (nghiTTS, vieNeu, vtts, viPocket, vietTiny, dongLao, tools)
    }

    /// Xoá mục khỏi **đúng** từ điển mà chip trỏ tới, rồi gỡ chip đó khỏi danh sách.
    ///
    /// Gỡ chip **sau khi** xoá thành công: xoá lỗi mà chip đã biến mất thì người dùng tưởng đã xong.
    /// Không dựng lại cả danh sách gợi ý sau khi xoá — phần còn lại không đổi, dựng lại chỉ tốn thêm một
    /// lượt `EspeakPhonemizer` (hàm C giữ `NSLock` dùng chung với đường tổng hợp).
    func deleteEntry(_ pending: PendingDeletion) {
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
                case .viPocketLibrary:
                    try await ViPocketPhoneticDictionary.shared.delete(key: pending.lookupKey)
                case .vietTinyLibrary:
                    try await VietTinyPhoneticDictionary.shared.delete(key: pending.lookupKey)
                case .dongLaoLibrary:
                    try await DongLaoPhoneticDictionary.shared.delete(key: pending.lookupKey)
                case .toolLibrary:
                    guard let tool = pending.tool else { return }
                    try TTSToolPhoneticDictionary.shared.delete(tool: tool, key: pending.lookupKey)
                case .japanese, .englishIPA, .englishRule:
                    return
                }
                suggestions.removeAll { $0.origin == pending.origin && $0.tool == pending.tool && $0.text == pending.text }
                ToastManager.shared.show(
                    message: "Đã xoá \"\(pending.lookupKey)\" khỏi \(dictionaryName(pending.origin, tool: pending.tool))",
                    type: .success
                )
            } catch {
                ToastManager.shared.show(message: "Xoá thất bại: \(error.localizedDescription)", type: .error)
            }
        }
    }

    /// Tên hiển thị của từ điển theo nguồn chip — dùng cho nhãn menu xoá và toast.
    func dictionaryName(_ origin: TTSPhoneticSuggestion.Origin, tool: String? = nil) -> String {
        switch origin {
        case .nghiTTSLibrary: return "từ điển NghiTTS"
        case .vieNeuLibrary: return "từ điển VieNeu-TTS"
        case .vttsLibrary: return "từ điển vtts"
        case .viPocketLibrary: return "từ điển ViPocket"
        case .vietTinyLibrary: return "từ điển VietTiny"
        case .dongLaoLibrary: return "từ điển DongLao"
        case .toolLibrary: return "từ điển " + (tool.map(TTSToolPhoneticDictionary.displayName(forTool:)) ?? "trình đọc")
        case .japanese, .englishIPA, .englishRule: return "từ điển"
        }
    }
}
