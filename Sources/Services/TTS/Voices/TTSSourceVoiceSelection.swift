import Foundation
import Observation

/// Giọng đang chọn làm **nguồn** cho việc khác ngoài đọc truyện (mẫu nhân bản giọng, thuyết minh phim). Sheet chọn trình
/// đọc / giọng đọc của Cài đặt TTS nhận đối tượng này thì chỉ ghi vào đây, **không** đụng giọng của trình đọc chính hay
/// giọng dự phòng.
///
/// `optionId` = `CloneSampleSynthesizer.Option.id` — trùng khoá thử giọng của các danh sách ("siri:…", "nghi:…", "vtts:…",
/// "vipocket:…", "viettiny:…", "donglao:…", "ext:<gói>:…"); VieNeu là "vieneu-nano:…" / "vieneu-turbo:…".
@MainActor
@Observable
final class TTSSourceVoiceSelection {
    /// Có tiện ích TTS online trong danh sách không.
    let allowsOnline: Bool
    private(set) var options: [CloneSampleSynthesizer.Option] = []
    /// `TTSManager.tool` của trình đang chọn.
    private(set) var tool = ""
    private(set) var optionId = ""
    /// Người dùng đã chạm chọn. Chưa chạm thì giọng đang hiện chỉ là mặc định — bên gọi đừng lưu nó thành lựa chọn.
    private(set) var isUserChosen = false
    /// Giọng do app chọn khi đổi trình ⇒ danh mục đọc đĩa xong mà giọng này chưa tải thì được chọn lại.
    @ObservationIgnored private var isAutoPicked = true
    /// Giọng mặc định khi người dùng chưa chọn; nhận danh sách giọng dùng được ngay, không gồm giọng online.
    @ObservationIgnored private let defaultOption: @MainActor ([CloneSampleSynthesizer.Option]) -> CloneSampleSynthesizer.Option?

    /// Mặc định là vtts: có sẵn trong app nên luôn dùng được, không phải gọi mạng.
    init(
        allowsOnline: Bool,
        defaultOption: @escaping @MainActor ([CloneSampleSynthesizer.Option]) -> CloneSampleSynthesizer.Option? = { ready in
            ready.first { $0.kind.tool == VttsTTSService.tool } ?? ready.first
        }
    ) {
        self.allowsOnline = allowsOnline
        self.defaultOption = defaultOption
    }

    var selected: CloneSampleSynthesizer.Option? {
        options.first { $0.id == optionId }
    }

    /// Đọc lại danh mục (không mạng, không tải model). Giọng đang chọn không còn ⇒ chọn giọng khác cùng trình.
    func refresh() {
        options = CloneSampleSourceCatalog.options().filter { allowsOnline || !$0.isOnline }
        guard isUserChosen else {
            let option = defaultOption(options.filter { $0.isReady && !$0.isOnline })
            tool = option?.kind.tool ?? VttsTTSService.tool
            optionId = option?.id ?? ""
            return
        }
        guard let current = selected else {
            pickVoice()
            return
        }
        if isAutoPicked, !current.isReady { pickVoice() }
    }

    func select(tool newTool: String) {
        guard newTool != tool else { return }
        isUserChosen = true
        tool = newTool
        pickVoice()
    }

    func select(optionId id: String) {
        optionId = id
        if let option = options.first(where: { $0.id == id }) { tool = option.kind.tool }
        isUserChosen = true
        isAutoPicked = false
        // Giọng vừa tải trong sheet có thể chưa ở bản danh mục đang giữ.
        refresh()
    }

    private func pickVoice() {
        let candidates = options.filter { $0.kind.tool == tool }
        let stored = UserDefaults.standard.string(forKey: "extVoice_\(tool)") ?? ""
        let picked = candidates.first { $0.isOnline && $0.kind.voiceId == stored }
            ?? candidates.first(where: \.isReady)
            ?? candidates.first
        optionId = picked?.id ?? ""
        isAutoPicked = true
    }

    /// `Option.id` của một giọng VieNeu.
    nonisolated static func optionId(for selection: VieNeuVoiceSelection) -> String {
        (selection.model == .nano ? "vieneu-nano:" : "vieneu-turbo:") + selection.voiceId
    }
}

extension CloneSampleSynthesizer.Option.Kind {
    /// `TTSManager.tool` tương ứng.
    var tool: String {
        switch self {
        case .siri: return "system"
        case .ext(let packageId, _, _, _, _): return packageId
        case .nghi: return "nghitts"
        case .vieneuNano, .vieneuTurbo: return "vieneu"
        case .vtts: return VttsTTSService.tool
        case .vipocket: return ViPocketModelStore.tool
        case .viettiny: return VietTinyModelStore.tool
        case .donglao: return DongLaoModelStore.tool
        }
    }

    var voiceId: String {
        switch self {
        case .siri(let id), .nghi(let id), .vieneuNano(let id), .vieneuTurbo(let id),
             .vtts(let id), .vipocket(let id), .viettiny(let id), .donglao(let id):
            return id
        case .ext(_, _, _, let id, _): return id
        }
    }

    /// Lựa chọn VieNeu tương ứng; trình khác ⇒ `nil`.
    var vieNeuSelection: VieNeuVoiceSelection? {
        switch self {
        case .vieneuNano(let id): return VieNeuVoiceSelection(model: .nano, voiceId: id)
        case .vieneuTurbo(let id): return VieNeuVoiceSelection(model: .turbo, voiceId: id)
        default: return nil
        }
    }
}
