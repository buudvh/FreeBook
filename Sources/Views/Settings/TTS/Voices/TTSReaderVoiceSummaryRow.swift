import SwiftUI

/// Hàng **"Giọng đọc"** của Cài đặt TTS khi trình đọc là Siri / NghiTTS / tiện ích (VieNeu có
/// `VieNeuVoiceSummaryRow`): tên giọng trình đọc đang dùng, dòng phụ theo trình đọc, badge Nhẹ / Online. Bấm ⇒ sheet chọn
/// giọng (`onTap`).
///
/// - Siri: "Tiếng Việt · <chất lượng>" (`SiriVoiceList`). NghiTTS: dung lượng giọng đã tải, chưa tải ⇒ dòng cam
///   (`NghiVoiceDirectory`). Tiện ích: ngôn ngữ của giọng (`ExtensionTTSVoiceList`). vtts: "Có sẵn
///   trong app · 2,6 MB" (mockup anh Bửu duyệt), giọng tải thêm "Đã tải · <dung lượng>" / chưa tải ⇒ dòng cam
///   (1.3.1304), giọng tự nhập "Giọng tự nhập · <dung lượng>" (1.3.1043); giọng theo
///   `TTSManager.vttsDisplayedVoice()` (màn Giọng dự phòng đọc giọng đã lưu, không phải `selectedVoice` của trình đọc
///   online).
/// - Hàng tự nạp danh sách giọng của trình đọc khi hiện ra / khi đổi trình đọc (`.task(id:)`) — trước đây
///   `TTSSettingsView.onAppear` làm việc này.
struct TTSReaderVoiceSummaryRow: View {
    let engine: TTSVoiceEngine
    /// Có ⇒ hiện giọng này (giọng nguồn, `TTSSourceVoiceSelection`) thay vì giọng của trình đọc.
    var voiceId: String? = nil
    let onTap: () -> Void

    @ObservedObject private var ttsManager = TTSManager.shared
    /// Tải / xoá model ở nền (sheet chọn giọng, màn khác) ⇒ hàng tóm tắt tự vẽ lại theo trạng thái
    /// mới, không chờ đổi trình đọc. Đọc `isInstalled` từ đĩa trong `currentSummary` nên chỉ cần
    /// nghe thay đổi của trung tâm tải.
    @ObservedObject private var downloads = ModelDownloadCenter.shared

    var body: some View {
        let summary = currentSummary
        TTSVoiceSummaryRow(
            name: summary.name,
            detail: summary.detail,
            isMissing: summary.isMissing,
            badge: engine.badge,
            onTap: onTap
        )
        .task(id: engine) { loadVoices() }
    }

    private func loadVoices() {
        switch engine {
        case .siri: SiriVoiceList.shared.reload()
        case .nghi: NghiVoiceDirectory.shared.reload()
        case .vtts:
            VttsImportedVoiceRepository.shared.reload()
            VttsVoiceDownloadRepository.shared.reload()
        case .vipocket, .viettiny, .donglao:
            break
        case .ext(let packageId):
            // Giọng nguồn: danh sách của đúng tiện ích đã có thì dùng lại, khỏi chạy script mỗi lần hàng hiện.
            let list = ExtensionTTSVoiceList.shared
            guard voiceId == nil || list.packageId != packageId || !list.hasLoaded else { return }
            list.load(packageId: packageId)
        }
    }

    private var currentSummary: (name: String, detail: String?, isMissing: Bool) {
        let selected = voiceId ?? ttsManager.selectedVoice
        switch engine {
        case .siri:
            let list = SiriVoiceList.shared
            if let voice = list.voice(id: selected) {
                return (voice.name, voice.detail, false)
            }
            return (list.hasLoaded ? "Chưa chọn giọng" : "Siri", nil, false)
        case .nghi:
            let directory = NghiVoiceDirectory.shared
            let name = voiceId.map { id in (directory.catalog + directory.mine).first { $0.id == id }?.name ?? "" }
                ?? directory.readerVoiceName(tool: ttsManager.tool, selectedVoice: selected)
            guard !name.isEmpty else { return ("Chưa chọn giọng", nil, false) }
            let voice = directory.voice(named: name)
            if let bytes = directory.bytes(of: voice) {
                return (voice.name, NghiVoiceDirectory.sizeText(bytes), false)
            }
            // Lần vẽ đầu (trước khi đọc đĩa xong) chưa biết đã tải hay chưa ⇒ chưa hiện cảnh báo.
            return (voice.name, nil, directory.hasLoaded)
        case .vtts:
            let voice = voiceId.map { VttsVoice.resolve($0) } ?? ttsManager.vttsDisplayedVoice()
            if voice.isBundled { return (voice.displayName, "Có sẵn trong app · 2,6 MB", false) }
            if voice.download != nil {
                // Giọng tải thêm (1.3.1304): chưa tải ⇒ dòng cam (trình đọc tạm đọc bằng giọng mặc định); lần vẽ đầu chưa
                // đọc đĩa xong ⇒ chưa cảnh báo.
                let downloads = VttsVoiceDownloadRepository.shared
                if let bytes = downloads.installedBytes[voice.id] {
                    return (voice.displayName, "Đã tải · " + VttsImportedVoiceRepository.sizeText(bytes), false)
                }
                return (voice.displayName, nil, downloads.hasLoaded)
            }
            // Giọng tự nhập (1.3.1043): dung lượng đọc từ đĩa; lần vẽ đầu chưa đọc xong ⇒ chỉ ghi "Giọng tự nhập".
            let bytes = VttsImportedVoiceRepository.shared.entry(id: voice.id)?.bytes
            let detail = bytes.map { "Giọng tự nhập · " + VttsImportedVoiceRepository.sizeText($0) } ?? "Giọng tự nhập"
            return (voice.displayName, detail, false)
        case .vipocket:
            _ = downloads.entries
            let voice = ViPocketModelStore.voices.first { $0.id == voiceId } ?? ViPocketModelStore.storedVoice
            if ViPocketModelStore.isInstalled {
                return (voice.name, "Đã tải · 44,7 MB", false)
            }
            return (voice.name, "Chưa tải model", true)
        case .viettiny:
            _ = downloads.entries
            let voice = VietTinyModelStore.voices.first { $0.id == voiceId } ?? VietTinyModelStore.storedVoice
            if VietTinyModelStore.isInstalled {
                return (voice.name, "Đã tải · 7,0 MB · 24 giọng", false)
            }
            return (voice.name, "Chưa tải bundle giọng", true)
        case .donglao:
            let voice = voiceId.flatMap { DongLaoVoiceCatalog.voice(id: $0) } ?? ttsManager.dongLaoDisplayedVoice()
            guard DongLaoModelStore.isInstalled else {
                return (voice.name, "Chưa tải model", true)
            }
            guard DongLaoModelStore.isVoiceInstalled(voiceID: voice.id) else {
                return (voice.name, "Chưa tải giọng", true)
            }
            return (voice.name, "Đã tải · 42,4 MB", false)
        case .ext(let packageId):
            let list = ExtensionTTSVoiceList.shared
            let isCurrent = list.packageId == packageId
            if isCurrent, let voice = list.voice(id: selected) {
                return (voice.name, voice.language.isEmpty ? nil : voice.language, false)
            }
            let loading = !isCurrent || list.isLoading
            return (selected.isEmpty ? "Chưa chọn giọng" : selected, loading ? "Đang tải giọng…" : nil, false)
        }
    }
}
