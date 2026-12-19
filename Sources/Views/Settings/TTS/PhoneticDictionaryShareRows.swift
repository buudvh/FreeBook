import SwiftUI

/// Hàng **"Nhập từ TTS khác"** trong ngăn kéo của màn từ điển phiên âm (1.3.1390,
/// anh Bửu: chia sẻ/nhập từ điển giữa các TTS, 3 option như nhập file): liệt kê mọi
/// trình offline trong `OfflineTTSRegistry` trừ chính nó, chạm một trình ⇒ popup
/// chọn cách nhập (`dataImportModePopup`: Thay thế toàn bộ / Gộp / Chỉ thêm key mới)
/// ⇒ `PhoneticDictionaryImporter.importFromTTS`, khoá chuẩn hoá theo đích.
struct PhoneticDictionaryShareRows: View {
    /// `TTSManager.tool` của từ điển đang mở (đích).
    let destinationTool: String
    /// Nạp lại danh sách sau khi nhập xong.
    let onImported: () -> Void

    @Binding var pendingSource: OfflineTTSRegistry.Descriptor?
    @Binding var showingModePopup: Bool

    var body: some View {
        SideDrawerDivider()
        SideDrawerSectionHeader("Nhập từ TTS khác")
        ForEach(OfflineTTSRegistry.all.filter { $0.tool != destinationTool }) { source in
            SideDrawerActionRow(source.shortName, systemImage: "arrow.left.arrow.right") {
                pendingSource = source
                showingModePopup = true
            }
        }
    }

}

