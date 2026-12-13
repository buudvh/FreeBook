import SwiftUI

/// Mục **"Phát âm"** của màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt) — gộp "Quản lý riêng của trình đọc"
/// (phần phát âm), "Quản lý thay thế ký tự" (từ "Cấu hình giọng nói") và "Tiền Xử Lý Số Rời Rạc" cũ:
/// 1. hàng riêng của trình đọc — `TTSReaderPronunciationRows`, dùng chung với màn Giọng dự phòng (thêm công tắc phát âm của
///    một trình đọc thì thêm ở đó);
/// 2. "Thay thế ký tự" (sheet `TTSReplacementManagerView`);
/// 3. "Chuẩn hoá cách đọc số" — chỉ trình đọc offline (trình đọc online có giọng dự phòng thì chỉnh ở màn Giọng dự phòng);
/// 4. "Ngắt cụm số".
extension TTSSettingsView {
    var pronunciationSection: some View {
        Section {
            // "Siri giọng hay (Phím tắt)" dùng từ điển phiên âm + "Phiên âm tiếng Nhật" của Siri.
            TTSReaderPronunciationRows(tool: SiriShortcutTTSSettings.pronunciationTool(for: ttsManager.tool), vieNeuFlags: vieNeuJapaneseFlags)
            Button { showingReplacementManagerSheet = true } label: {
                HStack(spacing: 12) {
                    TTSSettingsIconLabel("Thay thế ký tự", icon: .system("pencil"))
                    Spacer(minLength: 8)
                    TTSSettingsIconLabel.disclosure
                }
                .contentShape(Rectangle())
            }
            if TTSManager.isLocalEngine(ttsManager.tool) {
                TTSNumericNormalizationRow()
            }
            TTSNumberSeparatorMenuRow()
        } header: {
            TTSSettingsSectionHeader("Phát âm", help: pronunciationHelpParagraphs)
        }
    }

    private var pronunciationHelpParagraphs: [LocalizedStringKey] {
        let tool = ttsManager.tool
        var paragraphs = TTSReaderPronunciationRows.helpParagraphs(forTool: SiriShortcutTTSSettings.pronunciationTool(for: tool))
        if TTSManager.isLocalEngine(tool) {
            paragraphs += TTSNumericNormalizationRow.helpParagraphs
        }
        paragraphs.append(TTSNumberSeparatorMenuRow.helpParagraph)
        return paragraphs
    }
}
