import SwiftUI

/// Các hàng **riêng của trình đọc** đầu mục "Phát âm" — dùng chung Cài đặt TTS kiểu thẻ (`TTSSettingsView+Pronunciation`,
/// mọi trình đọc) và màn Giọng dự phòng (`TTSFallbackVoiceSettingsView`, NghiTTS / VieNeu / vtts; 2026-12-05 chuẩn hoá theo
/// kiểu thẻ). Thêm công tắc phát âm cho một trình đọc ⇒ thêm **ở đây** là cả hai màn cùng có.
/// - VieNeu: công tắc từ điển phiên âm (mặc định **bật** từ 1.3.1386 — VieNeu chỉ gấp macron về ASCII, `VieNeuJapanesePreprocessor`),
///   "Phiên âm tiếng Nhật" (chung Nano và Turbo), "Đọc chậm đoạn có tên" (Nano, `VieNeuNameFrameBoost`), từ điển tiếng Nhật
///   (một hàng cao cố định: đã tải ⇒ lối vào, chưa tải ⇒ "Chưa tải · Tải", `VieNeuJapaneseDictionaryRow`);
/// - NghiTTS: từ điển phiên âm cá nhân, tiền xử lý & ngắt nghỉ, "Phiên âm tiếng Nhật";
/// - vtts / ViPocket / VietTiny / DongLao / Siri / TTS tiện ích: hàng gộp "Từ điển phiên âm … · Bật ›" (công tắc Áp dụng ở đầu trang từ điển)
///   + "Phiên âm tiếng Nhật".
///
/// Đặt **bên trong** một `Section` (mỗi view con là một hàng). Các công tắc đổi chữ đưa vào engine nằm trong
/// `TTSSettingsSnapshot` + fingerprint giọng dự phòng ⇒ đổi rồi đóng Cài đặt là dựng lại đoạn.
struct TTSReaderPronunciationRows: View {
    /// `TTSManager.tool` của trình đọc — màn Giọng dự phòng truyền `rawValue` của engine dự phòng (trùng tên tool).
    let tool: String
    @ObservedObject var vieNeuFlags: VieNeuJapaneseFlags

    init(tool: String, vieNeuFlags: VieNeuJapaneseFlags) {
        self.tool = tool
        self.vieNeuFlags = vieNeuFlags
    }

    var body: some View {
        if tool == TTSJapaneseTransliterationSettings.vieNeuTool {
            Toggle(isOn: $vieNeuFlags.dictionaryEnabled) {
                TTSSettingsIconLabel("Từ điển phiên âm VieNeu", icon: .system("book.closed"))
            }
            .accessibilityLabel("Áp dụng từ điển phiên âm VieNeu")
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
            TTSSettingsMenuRow(
                "Đọc chậm đoạn có tên",
                icon: .system("stopwatch"),
                selection: $vieNeuFlags.nameFrameBoost,
                options: VieNeuNameFrameBoost.Mode.allCases,
                optionTitle: { $0.title }
            )
            VieNeuJapaneseDictionaryRow(flags: vieNeuFlags)
        } else if tool == TTSJapaneseTransliterationSettings.nghiTool {
            NavigationLink(destination: TTSDictionaryEditView()) {
                TTSSettingsIconLabel("Từ điển phiên âm cá nhân", icon: .system("book.closed"))
            }
            NavigationLink(destination: NghiTTSSettingsView()) {
                TTSSettingsIconLabel("Tiền xử lý & ngắt nghỉ", icon: .system("slider.horizontal.3"))
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        } else if tool == TTSManager.VttsSettings.tool {
            // Từ điển phiên âm vtts (1.3.1041) — khoá `VttsPhoneticDictionary.enabledKey`, mặc định bật.
            TTSPhoneticDictionaryLinkRow("Từ điển phiên âm vtts", isEnabled: { VttsPhoneticDictionary.isEnabled }) {
                VttsPhoneticDictionaryView(showsApplyToggle: true)
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        } else if tool == TTSManager.ViPocketSettings.tool {
            // Từ điển phiên âm ViPocket — khoá `ViPocketPhoneticDictionary.enabledKey`, mặc định bật.
            TTSPhoneticDictionaryLinkRow("Từ điển phiên âm ViPocket", isEnabled: { ViPocketPhoneticDictionary.isEnabled }) {
                ViPocketPhoneticDictionaryView(showsApplyToggle: true)
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        } else if tool == TTSManager.VietTinySettings.tool {
            // Từ điển phiên âm VietTiny — khoá `VietTinyPhoneticDictionary.enabledKey`, mặc định bật.
            TTSPhoneticDictionaryLinkRow("Từ điển phiên âm VietTiny", isEnabled: { VietTinyPhoneticDictionary.isEnabled }) {
                VietTinyPhoneticDictionaryView(showsApplyToggle: true)
            }
            TTSJapaneseTransliterationRow(tool: tool, showsIcon: true)
        } else if tool == TTSManager.DongLaoSettings.tool {
            // Từ điển phiên âm DongLao — khoá `DongLaoPhoneticDictionary.enabledKey`, mặc định bật.
            TTSPhoneticDictionaryLinkRow("Từ điển phiên âm DongLao", isEnabled: { DongLaoPhoneticDictionary.isEnabled }) {
                DongLaoPhoneticDictionaryView(showsApplyToggle: true)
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

    /// Phần giải thích của các hàng trên (nơi gọi nối thêm giải thích của hàng chung như "Chuẩn hóa cách đọc số").
    static func helpParagraphs(forTool tool: String) -> [LocalizedStringKey] {
        switch tool {
        case TTSJapaneseTransliterationSettings.vieNeuTool:
            return [
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool),
                VieNeuJapaneseFlags.nameFrameBoostHelp
            ]
        case TTSJapaneseTransliterationSettings.nghiTool:
            return [TTSJapaneseTransliterationRow.helpParagraph(forTool: tool)]
        case TTSManager.ViPocketSettings.tool:
            return [
                viPocketDictionaryHelp,
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool),
                TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote
            ]
        case TTSManager.VietTinySettings.tool:
            return [
                vietTinyDictionaryHelp,
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool),
                TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote
            ]
        case TTSManager.DongLaoSettings.tool:
            return [
                dongLaoDictionaryHelp,
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool),
                TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote
            ]
        case TTSManager.VttsSettings.tool:
            return [
                vttsDictionaryHelp,
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool),
                TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote
            ]
        default:
            guard TTSToolPhoneticDictionary.supports(tool) else {
                return [TTSJapaneseTransliterationRow.helpParagraph(forTool: tool)]
            }
            return [
                TTSToolPhoneticDictionaryRows.helpParagraph,
                TTSPhoneticDictionaryLinkRow<EmptyView>.switchNote,
                TTSJapaneseTransliterationRow.helpParagraph(forTool: tool)
            ]
        }
    }


    static let viPocketDictionaryHelp: LocalizedStringKey =
        "**Từ điển phiên âm ViPocket**: từ gốc → cách đọc tiếng Việt, riêng cho ViPocket (không đụng từ điển NghiTTS / VieNeu / vtts). Áp trước \"Phiên âm tiếng Nhật\" nên mục anh tự thêm luôn thắng. Thêm nhanh: bôi đen một từ trong truyện › **Phiên âm** › **Lưu vào ViPocket**."

    static let vietTinyDictionaryHelp: LocalizedStringKey =
        "**Từ điển phiên âm VietTiny**: từ gốc → cách đọc tiếng Việt, riêng cho VietTiny (không đụng từ điển NghiTTS / VieNeu / vtts / ViPocket). Áp trước \"Phiên âm tiếng Nhật\" nên mục anh tự thêm luôn thắng. Thêm nhanh: bôi đen một từ trong truyện › **Phiên âm** › **Lưu vào VietTiny**."

    static let dongLaoDictionaryHelp: LocalizedStringKey =
        "**Từ điển phiên âm DongLao**: từ gốc → cách đọc tiếng Việt, riêng cho DongLao (không đụng từ điển NghiTTS / VieNeu / vtts / ViPocket). Áp trước \"Phiên âm tiếng Nhật\" nên mục anh tự thêm luôn thắng. Thêm nhanh: bôi đen một từ trong truyện › **Phiên âm** › **Lưu vào DongLao**."

    /// Câu giải thích từ điển phiên âm vtts (1.3.1041).
    static let vttsDictionaryHelp: LocalizedStringKey =
        "**Từ điển phiên âm vtts**: từ gốc → cách đọc tiếng Việt, riêng cho vtts (không đụng từ điển NghiTTS / VieNeu). Áp trước \"Phiên âm tiếng Nhật\" nên mục anh tự thêm luôn thắng. Thêm nhanh: bôi đen một từ trong truyện › **Phiên âm** › **Lưu vào vtts**."
}
