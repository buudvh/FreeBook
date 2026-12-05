import SwiftUI

/// Mục **"Phát âm"** của màn Cài đặt TTS kiểu thẻ (2026-12-05, mockup anh Bửu duyệt) — gộp "Quản lý riêng của trình đọc"
/// (phần phát âm), "Quản lý thay thế ký tự" (từ "Cấu hình giọng nói") và "Tiền Xử Lý Số Rời Rạc" cũ:
/// 1. hàng riêng của trình đọc — VieNeu: công tắc từ điển phiên âm, "Phiên âm tiếng Nhật", "Đọc chậm đoạn có tên", từ điển
///    tiếng Nhật (`vieNeuPronunciationRows`); NghiTTS: từ điển phiên âm cá nhân, tiền xử lý & ngắt nghỉ, "Phiên âm tiếng
///    Nhật"; vtts / Siri / TTS tiện ích: hàng gộp "Từ điển phiên âm … · Bật ›" (công tắc Áp dụng ở đầu trang từ điển) +
///    "Phiên âm tiếng Nhật";
/// 2. "Thay thế ký tự" (sheet `TTSReplacementManagerView`);
/// 3. "Chuẩn hoá cách đọc số" — chỉ trình đọc offline (trình đọc online có giọng dự phòng thì chỉnh ở màn Giọng dự phòng);
/// 4. "Ngắt cụm số".
extension TTSSettingsView {
    var pronunciationSection: some View {
        Section {
            readerPronunciationRows
            Button { showingReplacementManagerSheet = true } label: {
                HStack(spacing: 12) {
                    TTSSettingsIconLabel("Thay thế ký tự", icon: .system("pencil"))
                    Spacer(minLength: 8)
                    TTSSettingsIconLabel.disclosure
                }
                .contentShape(Rectangle())
            }
            if TTSManager.isLocalEngine(ttsManager.tool) {
                TTSNumericNormalizationRow(showsIcon: true)
            }
            TTSNumberSeparatorMenuRow()
        } header: {
            TTSSettingsSectionHeader("Phát âm", help: pronunciationHelpParagraphs)
        }
    }

    @ViewBuilder
    private var readerPronunciationRows: some View {
        let tool = ttsManager.tool
        if tool == "vieneu" {
            vieNeuPronunciationRows
        } else if tool == "nghitts" {
            NavigationLink(destination: TTSDictionaryEditView()) {
                TTSSettingsIconLabel("Từ điển phiên âm cá nhân", icon: .system("book.closed"))
            }
            NavigationLink(destination: NghiTTSSettingsView()) {
                TTSSettingsIconLabel("Tiền xử lý & ngắt nghỉ", icon: .system("slider.horizontal.3"))
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        } else if tool == TTSManager.VttsSettings.tool {
            TTSPhoneticDictionaryLinkRow("Từ điển phiên âm vtts", isEnabled: { VttsPhoneticDictionary.isEnabled }) {
                VttsPhoneticDictionaryView(showsApplyToggle: true)
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        } else {
            // Siri / TTS tiện ích: từ điển phiên âm riêng (1.3.1211). `.id` ⇒ đổi trình đọc là dựng lại hàng.
            if TTSToolPhoneticDictionary.supports(tool) {
                TTSPhoneticDictionaryLinkRow("Từ điển phiên âm", isEnabled: { TTSToolPhoneticDictionary.isEnabled(forTool: tool) }) {
                    TTSToolPhoneticDictionaryView(tool: tool, showsApplyToggle: true)
                }
                .id(tool)
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        }
    }

    private var pronunciationHelpParagraphs: [LocalizedStringKey] {
        let tool = ttsManager.tool
        var paragraphs: [LocalizedStringKey]
        if tool == "vieneu" {
            paragraphs = Self.vieNeuPronunciationHelp
        } else if tool == TTSManager.VttsSettings.tool {
            paragraphs = VttsReaderManagementRows.helpParagraphs
            paragraphs.append(TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote)
        } else if tool != "nghitts", TTSToolPhoneticDictionary.supports(tool) {
            paragraphs = [
                TTSToolPhoneticDictionaryRows.helpParagraph,
                TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote,
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool)
            ]
        } else {
            paragraphs = [TTSJapaneseTransliterationRow.helpParagraph(forTool: tool)]
        }
        if TTSManager.isLocalEngine(tool) {
            paragraphs += TTSNumericNormalizationRow.helpParagraphs
        }
        paragraphs.append(TTSNumberSeparatorMenuRow.helpParagraph)
        return paragraphs
    }
}
