import Foundation

/// Giọng dùng được cho thuyết minh: mọi giọng offline đã sẵn sàng của app (kể cả Siri), lấy từ
/// `CloneSampleSourceCatalog` nên trình đọc mới tự có mặt.
@MainActor
enum VideoDubbingVoices {
    /// Danh mục đọc đĩa ngoài main ⇒ gọi xong phải chờ một nhịp rồi mới `ready()` cho đủ giọng.
    static func reload() {
        SiriVoiceList.shared.reload()
        NghiVoiceDirectory.shared.reload()
        VieNeuVoiceDirectory.shared.reload()
        VttsImportedVoiceRepository.shared.reload()
    }

    static func ready() -> [CloneSampleSynthesizer.Option] {
        CloneSampleSourceCatalog.options().filter { !$0.isOnline && $0.isReady }
    }

    /// Giọng đã chọn; chưa chọn thì giọng của trình đọc, rồi giọng offline đầu tiên, cuối cùng mới tới Siri.
    static func resolve(id: String, in options: [CloneSampleSynthesizer.Option]) -> CloneSampleSynthesizer.Option? {
        if let chosen = options.first(where: { $0.id == id }) { return chosen }
        let readerVoice = TTSManager.shared.selectedVoice
        if !readerVoice.isEmpty, let same = options.first(where: { $0.id.hasSuffix(":\(readerVoice)") }) { return same }
        return options.first { !$0.id.hasPrefix("siri:") } ?? options.first
    }
}
