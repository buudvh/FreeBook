import Foundation

/// Tiền xử lý **riêng cho VieNeu-TTS**: gấp macron + từ điển phiên âm VieNeu + tên kiểu Nhật đọc theo âm tiết — bước mã hoá
/// cuối của `OfflineTTSTextPipeline` (profile `.vieNeu`).
///
/// ## Ràng buộc cứng — KHÔNG có nhánh tiếng Anh
/// Không gọi `EnglishPhonemeTransliterator`, không gọi `EspeakPhonemizer`, và **không đọc
/// `PreprocessorRuntimeConfig`** (hai khoá `preprocessorTransliterationEnabled` /
/// `useEspeakIPAForEnglish` là của NghiTTS và sẽ kéo theo nhánh Anh/IPA). Token không phải tiếng Nhật và
/// không khớp từ điển thì **giữ nguyên** — đúng bằng hành vi trước khi có tính năng này, nên không hồi quy.
///
/// ## Vì sao đặt ở tầng service
/// `VieNeuTTSService` (Nano) và `VieNeuTurboTextFrontend` (Turbo) gọi pipeline ở tầng service nên **cả Reader lẫn
/// thử giọng** đi cùng một đường với bước đọc số.
enum VieNeuJapanesePreprocessor {

    /// Khoá `UserDefaults` **riêng của VieNeu** — cố ý **không** dùng `PreprocessorSettingKey` của NghiTTS. Mặc định
    /// **TẮT** (`bool(forKey:)` trả `false` khi khoá chưa có). Khoá phiên âm romaji (`vieneuJapaneseTransliterationEnabled`)
    /// không còn được đọc từ 1.3.899.
    static let dictionaryEnabledKey = "vieneuDictionaryEnabled"

    /// Gấp 5 nguyên âm macron về ASCII. **An toàn tuyệt đối, không cần cổng chặn**: `ā ī ū ē ō` không tồn
    /// tại trong bảng chữ tiếng Việt (a ă â e ê i o ô ơ u ư y + dấu thanh), nên phép gấp này **không thể**
    /// phá văn bản tiếng Việt. Đây cũng là lý do nó chạy **luôn**, không phụ thuộc cờ nào.
    private static let macronMap: [Character: Character] = [
        "ā": "a", "ī": "i", "ū": "u", "ē": "e", "ō": "o",
        "Ā": "A", "Ī": "I", "Ū": "U", "Ē": "E", "Ō": "O"
    ]

    static func foldMacrons(_ text: String) -> String {
        String(text.map { macronMap[$0] ?? $0 })
    }

    /// Bước mã hoá **cuối** của VieNeu trong `OfflineTTSTextPipeline` (`OfflineTTSTextProfile.Encoding.vieNeuRawPhonemes`),
    /// Nano và Turbo cùng gọi. `table` = bảng từ điển phiên âm VieNeu pipeline đã chụp (rỗng khi công tắc tắt);
    /// `nameSyllablesEnabled` = công tắc "Phiên âm tiếng Nhật" của VieNeu.
    ///
    /// Thứ tự quyết định (giữ nguyên như đã chốt trong plan):
    /// 0. gấp macron — **luôn**;
    /// 1. bảng rỗng và tắt đọc tên ⇒ trả luôn (đường nhanh, không token hoá);
    /// 2. từng token: **từ điển trước**, rồi tên kiểu Nhật viết hoa (`VieNeuJapaneseNameReader`, 1.3.950).
    ///
    /// **Phiên âm romaji tự động luôn tắt** từ 1.3.899 (công tắc "Tự động phiên âm tiếng Nhật" ở Cài đặt TTS đã bỏ): giá
    /// trị cũ ở khoá `vieneuJapaneseTransliterationEnabled` bị bỏ qua, không xoá — nhánh kana → romaji / romaji tự động
    /// (luôn nhận cờ `false`) đã gỡ cùng lối vào cũ `applyUsingStoredFlags`.
    static func encode(_ text: String, table: [String: String], nameSyllablesEnabled: Bool) -> String {
        let folded = foldMacrons(text)
        guard !table.isEmpty || nameSyllablesEnabled else { return folded }

        let pipelineInput = folded
        let source = pipelineInput as NSString
        let matches = PreprocessorRegex.token.matches(
            in: pipelineInput,
            options: [],
            range: NSRange(location: 0, length: source.length)
        )
        guard !matches.isEmpty else { return pipelineInput }

        var result = ""
        var lastOffset = 0
        var index = 0
        while index < matches.count {
            let match = matches[index]
            if match.range.location > lastOffset {
                result += source.substring(with: NSRange(location: lastOffset, length: match.range.location - lastOffset))
            }
            let token = source.substring(with: match.range)
            var consumedEnd = match.range.location + match.range.length
            // "Jun'ichi": bộ tách token cắt ở dấu nháy ⇒ ghép hai token liền nhau để tên được xét như một từ.
            if nameSyllablesEnabled, index + 1 < matches.count, consumedEnd < source.length,
               table.isEmpty || table[VieNeuJapaneseDictionary.normalizedKey(token)] == nil,
               source.character(at: consumedEnd) == 0x27, matches[index + 1].range.location == consumedEnd + 1,
               let joined = VieNeuJapaneseNameReader.replacement(
                   forHead: token, tail: source.substring(with: matches[index + 1].range)) {
                result += joined
                consumedEnd = matches[index + 1].range.location + matches[index + 1].range.length
                index += 1
            } else {
                result += replacement(for: token, table: table, nameSyllablesEnabled: nameSyllablesEnabled)
            }
            lastOffset = consumedEnd
            index += 1
        }
        if lastOffset < source.length {
            result += source.substring(with: NSRange(location: lastOffset, length: source.length - lastOffset))
        }
        return result
    }

    /// Một token: **từ điển thắng**, rồi tên kiểu Nhật. Không khớp gì thì trả nguyên token.
    private static func replacement(
        for token: String,
        table: [String: String],
        nameSyllablesEnabled: Bool
    ) -> String {
        // Bảng rỗng (từ điển tắt) thì khỏi chuẩn hoá khoá: bước này chạy cho **mọi** token của mọi đoạn đọc.
        if !table.isEmpty, let hit = table[VieNeuJapaneseDictionary.normalizedKey(token)] { return hit }
        // Tên kiểu Nhật viết hoa ⇒ phiên âm theo âm tiết (1.3.950). Đứng **sau** từ điển để người dùng sửa tay được; token
        // có gạch nối thì từ điển được tra lại theo từng phần bên trong (1.3.960).
        if nameSyllablesEnabled, let name = VieNeuJapaneseNameReader.replacement(for: token, dictionary: table) { return name }
        return token
    }
}
