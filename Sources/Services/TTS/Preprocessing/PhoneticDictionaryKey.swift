import Foundation

/// Khoá của từ điển phiên âm **NghiTTS** và **VieNeu-TTS** — giữ dấu tiếng Việt (1.3.1211, anh Bửu chọn "Đổi cả ba sang giữ
/// dấu"): bỏ khoảng trắng hai đầu, NFC, gấp **riêng** 5 nguyên âm macron `ā ī ū ē ō` (không có trong chữ Việt — bộ phiên âm
/// tiếng Nhật vốn gấp chúng trước khi tra: "Ryūjin" khớp mục "ryujin"), hạ chữ thường.
///
/// Trước 1.3.1211 hai từ điển gấp **mọi** dấu phụ (`folding(.diacriticInsensitive)`) ⇒ mục "ban" đọc thay cả "bàn" / "bán";
/// và NghiTTS lưu khoá chỉ hạ chữ thường mà tra bằng khoá gấp dấu ⇒ mục có dấu ("mangekyō", "hà") không bao giờ khớp. Nay
/// lưu và tra cùng một hàm. vtts giữ hàm riêng (`VttsPhoneticDictionary.normalizedKey` — giữ cả macron), từ điển của
/// Siri / Google / TTS tiện ích dùng hàm của vtts (`TTSToolPhoneticDictionary`).
enum PhoneticDictionaryKey {
    static func normalized(_ word: String) -> String {
        VieNeuJapanesePreprocessor.foldMacrons(
            word
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .precomposedStringWithCanonicalMapping
        )
        .lowercased()
    }
}
