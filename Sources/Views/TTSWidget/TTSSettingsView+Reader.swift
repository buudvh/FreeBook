import SwiftUI

/// Hàng **"Trình đọc"** của thẻ đầu màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt): menu chọn trình đọc, cuối
/// hàng tên ngắn "Siri · Hệ thống Apple", "VieNeu-TTS v3 · Offline"…; menu giữ nhãn đầy đủ và thứ tự của Picker cũ (Siri,
/// NghiTTS, VieNeu, vtts, rồi TTS tiện ích đã cài). Bên trong vẫn là `tool` (`VieNeu` một mục cho cả Nano lẫn Turbo — model
/// đi theo giọng, 1.3.898).
extension TTSSettingsView {
    /// Selection của menu "Trình đọc".
    var readerPickerSelection: Binding<String> {
        Binding(get: { ttsManager.tool }, set: { ttsManager.tool = $0 })
    }

    var readerMenuRow: some View {
        TTSSettingsMenuRow(
            "Trình đọc",
            selection: readerPickerSelection,
            options: readerOptions,
            optionTitle: { readerMenuTitle($0) },
            valueText: { readerTitle($0) }
        )
    }

    private var readerOptions: [String] {
        ["system", "nghitts", "vieneu", TTSManager.VttsSettings.tool, TTSManager.ViPocketSettings.tool, TTSManager.DongLaoSettings.tool] + ttsExtensions.map(\.packageId)
    }

    /// Nhãn trong menu — giữ chữ của Picker cũ.
    private func readerMenuTitle(_ tool: String) -> String {
        switch tool {
        case "system": return "Siri (Hệ thống Apple)"
        case "nghitts": return "NghiTTS (Piper Offline)"
        case "vieneu": return "VieNeu-TTS v3 (Offline)"
        case TTSManager.VttsSettings.tool: return "vtts Việt–Anh (Offline)"
        case TTSManager.ViPocketSettings.tool: return "ViPocket Việt–Anh (Offline)"
        case TTSManager.DongLaoSettings.tool: return "DongLao Việt–Anh (Offline)"
        default: return extensionName(tool)
        }
    }

    /// Chữ cuối hàng "Trình đọc".
    private func readerTitle(_ tool: String) -> String {
        switch tool {
        case "system": return "Siri · Hệ thống Apple"
        case "nghitts": return "NghiTTS (Piper) · Offline"
        case "vieneu": return "VieNeu-TTS v3 · Offline"
        case TTSManager.VttsSettings.tool: return "vtts Việt–Anh · Offline"
        case TTSManager.ViPocketSettings.tool: return "ViPocket Việt–Anh · Offline"
        case TTSManager.DongLaoSettings.tool: return "DongLao Việt–Anh · Offline"
        default: return extensionName(tool)
        }
    }

    /// Tên trình đọc ngắn cho tiêu đề mục của trang "Bộ đệm & tải trước".
    var readerShortName: String {
        switch ttsManager.tool {
        case "system": return "Siri"
        case "nghitts": return "NghiTTS"
        case "vieneu": return "VieNeu-TTS v3"
        case TTSManager.VttsSettings.tool: return "vtts Việt–Anh"
        case TTSManager.ViPocketSettings.tool: return "ViPocket Việt–Anh"
        case TTSManager.DongLaoSettings.tool: return "DongLao Việt–Anh"
        default: return extensionName(ttsManager.tool)
        }
    }

    /// Tên tiện ích theo `packageId` — tiện ích đã gỡ khỏi kho thì hiện `packageId`.
    private func extensionName(_ packageId: String) -> String {
        allExtensions.first(where: { $0.packageId == packageId })?.name ?? packageId
    }
}
