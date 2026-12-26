import SwiftUI

/// Mục "Thuyết minh" của ngăn kéo `⋯` trình phát. Chỉ có với phim phát bằng trình phát của app và có phụ đề rời.
struct VideoDubbingDrawerRow: View {
    let session: VideoPlaybackSession
    let controller: VideoPlayerController

    var body: some View {
        if session.embedContent == nil, session.hasSubtitles {
            let engine = VideoDubbingEngine.shared
            SideDrawerSectionHeader("Thuyết minh")
            SideDrawerToggleRow(
                "Đọc phụ đề bằng giọng TTS",
                systemImage: "waveform",
                isOn: Binding(
                    get: { engine.settings.isEnabled },
                    set: { value in engine.update { $0.isEnabled = value } }
                )
            )
            if engine.settings.isEnabled {
                if needsTranslation {
                    SideDrawerActionRow("Phim đang tắt dịch", glyph: .translate, detail: "Bật") {
                        controller.showsCaptionTranslationSheet = true
                    }
                }
                SideDrawerActionRow("Giọng và âm lượng", systemImage: "slider.horizontal.3", detail: detail(engine.voiceState)) {
                    controller.showsDubbingSheet = true
                }
            }
        }
    }

    /// Phụ đề chữ Hán mà phim tắt dịch ⇒ không có gì để đọc.
    private var needsTranslation: Bool {
        guard let launch = session.launch,
              session.cues.contains(where: { TranslateUtils.containsChinese($0.text) }) else { return false }
        return !MediaCaptionTranslator.shouldTranslate(bookId: launch.bookId, packageId: launch.extensionPackageId)
    }

    private func detail(_ state: VideoDubbingEngine.VoiceState) -> String? {
        switch state {
        case .idle: return nil
        case .preparing: return "Đang chuẩn bị"
        case .ready(let label): return label
        case .missing: return "Chưa có giọng"
        case .failed: return "Giọng bị lỗi"
        }
    }
}
