import Foundation

/// Mục của sheet chọn trình đọc + chữ cuối hàng "Trình đọc" — một nguồn cho mọi chỗ chọn trình đọc.
@MainActor
enum TTSReaderEngineItems {
    static var system: [TTSReaderEnginePickerSheet.Item] {
        [TTSReaderEnginePickerSheet.Item(tool: "system", title: "Siri", group: .system)]
    }

    /// Theo sổ đăng ký — trình đọc offline mới tự xuất hiện.
    static var offline: [TTSReaderEnginePickerSheet.Item] {
        OfflineTTSRegistry.all.map {
            TTSReaderEnginePickerSheet.Item(tool: $0.tool, title: shortTitle($0.menuTitle), group: .offline)
        }
    }

    /// Tiện ích TTS đã cài.
    static var online: [TTSReaderEnginePickerSheet.Item] {
        ExtensionLibraryRepository.shared.installed
            .filter { $0.type == ExtensionType.tts }
            .map { TTSReaderEnginePickerSheet.Item(tool: $0.packageId, title: $0.name, group: .online) }
    }

    /// Chữ cuối hàng: "Siri · Hệ thống Apple", "VieNeu-TTS v3 · Offline", tên tiện ích.
    static func rowTitle(_ tool: String) -> String {
        if tool == "system" { return "Siri · Hệ thống Apple" }
        return OfflineTTSRegistry.descriptor(tool: tool)?.rowTitle ?? extensionName(tool)
    }

    /// Tên tiện ích theo `packageId` — tiện ích đã gỡ khỏi kho thì hiện `packageId`.
    static func extensionName(_ packageId: String) -> String {
        ExtensionLibraryRepository.shared.catalog.first { $0.packageId == packageId }?.name ?? packageId
    }

    /// Bỏ hậu tố "(Offline)" / "(Piper Offline)" khỏi nhãn menu đầy đủ.
    private static func shortTitle(_ menuTitle: String) -> String {
        guard let openParen = menuTitle.firstIndex(of: "(") else { return menuTitle }
        return String(menuTitle[..<openParen]).trimmingCharacters(in: .whitespaces)
    }
}
