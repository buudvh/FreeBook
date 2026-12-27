import SwiftUI

/// Hàng **"Trình đọc"** của thẻ đầu màn Cài đặt TTS: hàng + sheet dùng chung với Giọng dự phòng, nhân bản giọng, thuyết
/// minh phim (`TTSReaderEngineRow`, `ttsReaderEnginePickerSheet`, mục ở `TTSReaderEngineItems`). Bên trong vẫn là `tool`
/// (`VieNeu` một mục cho cả Nano lẫn Turbo — model đi theo giọng, 1.3.898).
extension TTSSettingsView {
    var readerMenuRow: some View {
        TTSReaderEngineRow(title: TTSReaderEngineItems.rowTitle(ttsManager.tool)) {
            showingReaderEnginePicker = true
        }
    }

    /// Tên trình đọc ngắn cho tiêu đề mục của trang "Bộ đệm & tải trước".
    var readerShortName: String {
        if ttsManager.tool == "system" { return "Siri" }
        return OfflineTTSRegistry.descriptor(tool: ttsManager.tool)?.shortName
            ?? TTSReaderEngineItems.extensionName(ttsManager.tool)
    }
}
