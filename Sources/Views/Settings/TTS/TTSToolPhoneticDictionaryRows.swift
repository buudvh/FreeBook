import SwiftUI

/// Hai hàng **từ điển phiên âm** (1.3.1211, khuôn hai hàng từ điển vtts cũ): lối vào `TTSToolPhoneticDictionaryView` +
/// công tắc "Áp dụng từ điển phiên âm" (`TTSToolPhoneticDictionary.enabledKey(forTool:)`, mặc định bật). Áp ở tầng service
/// mỗi lượt tổng hợp ⇒ đổi là có hiệu lực từ đoạn tổng hợp kế tiếp.
///
/// Từ Cài đặt TTS kiểu thẻ (2026-12-05) chỉ còn dùng cho **từ điển chung** (`common`, Cài đặt › Nghe truyện (TTS)); từ điển
/// riêng của Siri / TTS tiện ích ở Cài đặt TTS › "Phát âm" là hàng gộp `TTSPhoneticDictionaryLinkRow` (công tắc ở đầu
/// trang từ điển, `TTSReaderPronunciationRows`). `supports` + `helpParagraph` vẫn dùng ở đó.
struct TTSToolPhoneticDictionaryRows: View {
    let tool: String
    @State private var isEnabled: Bool

    init(tool: String) {
        self.tool = tool
        _isEnabled = State(initialValue: TTSToolPhoneticDictionary.isEnabled(forTool: tool))
    }

    static func supports(_ tool: String) -> Bool {
        TTSToolPhoneticDictionary.supports(tool)
    }

    static let helpParagraph: LocalizedStringKey = "**Từ điển phiên âm**: từ gốc → cách đọc, riêng cho trình đọc này (không đụng từ điển của trình đọc khác). Khớp cả từ, giữ dấu (\"ban\" không đụng \"bàn\"); áp trước \"Phiên âm tiếng Nhật\" nên mục anh tự thêm luôn thắng. Thêm nhanh: bôi đen một từ trong truyện › **Phiên âm**, tích trình đọc này khi lưu. Gỡ TTS tiện ích là xoá luôn từ điển của nó."

    /// Hai hàng của **từ điển chung** (1.3.1213) ở Cài đặt › Nghe truyện (TTS).
    static var common: TTSToolPhoneticDictionaryRows {
        TTSToolPhoneticDictionaryRows(tool: TTSToolPhoneticDictionary.commonTool)
    }

    private var isCommon: Bool { tool == TTSToolPhoneticDictionary.commonTool }

    var body: some View {
        NavigationLink(destination: TTSToolPhoneticDictionaryView(tool: tool)) {
            Label(isCommon ? "Từ điển phiên âm chung" : "Từ điển phiên âm", systemImage: "character.book.closed")
        }
        Toggle(isCommon ? "Áp dụng từ điển phiên âm chung" : "Áp dụng từ điển phiên âm", isOn: $isEnabled)
            .onChange(of: isEnabled) { _, enabled in
                TTSToolPhoneticDictionary.setEnabled(enabled, forTool: tool)
            }
    }
}
