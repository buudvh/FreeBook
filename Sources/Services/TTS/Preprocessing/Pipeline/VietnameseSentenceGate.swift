import Foundation

/// Cổng câu tiếng Việt cho trình đọc **song ngữ** (vtts): luật đọc tiếng Việt chỉ chạy trong câu mà runtime sẽ đọc tiếng Việt,
/// câu tiếng Anh giữ nguyên chữ ("In 2020, …" để runtime đọc "twenty twenty").
///
/// Chép luật của runtime vtts (`Vendor/vtts/Sources/CVTTS/runtime/src/vtts_text.c`, chế độ `auto`):
/// - **Tách câu** (`vtts_text_to_ids_ex`): ranh giới ở khoảng trắng đứng ngay sau `.` `!` `?` `;` (và `؟ ؛ ۔`).
/// - **Chọn tiếng** (`v2_sentence`): tách câu theo khoảng trắng, mỗi mẩu bỏ ký tự mép (`is_edge`); mẩu không có chữ cái
///   thì bỏ qua; câu là tiếng Việt khi **≥ 20%** mẩu có chữ cái ngoài ASCII (`has_vi_letters` — kể cả đ, kana, chữ Hán), hoặc
///   không có mẩu nào. Câu toàn chữ ASCII ("Xem 5 kg") là tiếng Anh — để runtime quyết như nó vẫn làm.
///
/// "Chữ cái" ở đây là `isAlphabetic` của Unicode — gần đúng bảng chữ của runtime (chữ Việt, Latin có dấu, Hy Lạp, Cyrillic,
/// kana, Hán, Hangul); chữ hiếm ngoài các bảng đó có thể lệch, không ảnh hưởng truyện tiếng Việt.
enum VietnameseSentenceGate {
    /// Áp `transform` cho từng câu tiếng Việt của `text`; câu khác và khoảng trắng giữa câu giữ nguyên từng ký tự.
    static func transformVietnameseSentences(in text: String, _ transform: (String) -> String) -> String {
        var result = ""
        for sentence in sentences(of: text) {
            result += isVietnamese(sentence.body) ? transform(sentence.body) : sentence.body
            result += sentence.gap
        }
        return result
    }

    /// Câu và khoảng trắng theo sau nó; ghép `body + gap` của mọi phần lại ra đúng `text`. Khoảng trắng đầu chuỗi là một
    /// phần có `body` rỗng.
    static func sentences(of text: String) -> [(body: String, gap: String)] {
        let scalars = Array(text.unicodeScalars)
        var parts: [(body: String, gap: String)] = []
        var index = 0
        var start = 0
        while index < scalars.count, isSpace(scalars[index]) { index += 1 }
        if index > 0 {
            parts.append((body: "", gap: string(scalars[0..<index])))
            start = index
        }
        while index < scalars.count {
            guard isSpace(scalars[index]), index > start, sentenceEnders.contains(scalars[index - 1]) else {
                index += 1
                continue
            }
            let bodyEnd = index
            while index < scalars.count, isSpace(scalars[index]) { index += 1 }
            parts.append((body: string(scalars[start..<bodyEnd]), gap: string(scalars[bodyEnd..<index])))
            start = index
        }
        if start < scalars.count {
            parts.append((body: string(scalars[start..<scalars.count]), gap: ""))
        }
        return parts
    }

    /// `true` khi runtime vtts sẽ đọc câu này bằng tiếng Việt.
    static func isVietnamese(_ sentence: String) -> Bool {
        var words = 0
        var vietnamese = 0
        for chunk in sentence.unicodeScalars.split(whereSeparator: isSpace) {
            var scalars = Array(chunk)
            while let first = scalars.first, edgeCharacters.contains(first) { scalars.removeFirst() }
            while let last = scalars.last, edgeCharacters.contains(last) { scalars.removeLast() }
            guard scalars.contains(where: { $0.properties.isAlphabetic }) else { continue }
            words += 1
            if hasVietnameseLetters(scalars) { vietnamese += 1 }
        }
        return words == 0 || vietnamese * 5 >= words
    }

    // MARK: - Bảng của runtime

    /// `is_space_cp` (= `str.isspace()` của Python).
    private static func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.isWhitespace
    }

    private static let sentenceEnders: Set<Unicode.Scalar> = [".", "!", "?", ";", "\u{061F}", "\u{061B}", "\u{06D4}"]

    /// `is_edge`.
    private static let edgeCharacters: Set<Unicode.Scalar> = [
        ".", ",", ";", ":", "!", "?", "\"", "'", "(", ")", "[", "]", "{", "}",
        "\u{2026}", "\u{201C}", "\u{201D}", "\u{2018}", "\u{2019}", "\u{00AB}", "\u{00BB}", "\u{2013}", "\u{2014}",
        "\u{060C}", "\u{061B}", "\u{061F}",
    ]

    /// `has_vi_letters`: một chữ cái ngoài ASCII, hoặc dấu phụ tổ hợp ngay sau chữ ASCII.
    private static func hasVietnameseLetters(_ scalars: [Unicode.Scalar]) -> Bool {
        for (offset, scalar) in scalars.enumerated() {
            if scalar.value >= 0x80, scalar.properties.isAlphabetic, !isCombining(scalar) { return true }
            if isCombining(scalar), offset > 0, isASCIILetter(scalars[offset - 1]) { return true }
        }
        return false
    }

    private static func isCombining(_ scalar: Unicode.Scalar) -> Bool {
        (0x0300...0x036F).contains(scalar.value)
    }

    private static func isASCIILetter(_ scalar: Unicode.Scalar) -> Bool {
        (0x41...0x5A).contains(scalar.value) || (0x61...0x7A).contains(scalar.value)
    }

    private static func string(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }
}
