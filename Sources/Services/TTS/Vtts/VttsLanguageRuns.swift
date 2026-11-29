import Foundation

/// Câu nào runtime vtts phải đọc ở chế độ **"vi"** thay vì `auto` (anh Bửu: "Uzumaki. Kushina. Câu này đọc sai, ko đọc theo
/// phiên âm nhật" → "Lỗi của vtts nhé").
///
/// ## Vì sao
/// Runtime chọn tiếng **theo câu** (`vtts_text.c`, chế độ `auto`): câu có < 20% từ mang chữ Việt là câu tiếng Anh, và trong
/// câu tiếng Anh mọi từ Latin trơn đọc bằng G2P tiếng Anh. Phiên âm tiếng Nhật đổi "Uzumaki." thành "U du ma ki." — toàn chữ
/// ASCII ⇒ câu thành câu Anh ⇒ đọc như tiếng Anh. "Man ghê ki ô" không bị (có ê / ô); trong câu có dấu ("Kushina mỉm cười")
/// cũng không. Cách đọc từ điển phiên âm vtts toàn âm tiết Việt không dấu đứng một mình trong câu dính đúng lỗi này.
///
/// ## Luật
/// Tách chữ đã chuẩn bị thành câu **đúng luật tách câu của runtime** (`VietnameseSentenceGate.sentences`). Câu bị ép "vi"
/// khi: runtime sẽ coi là câu Anh (`VietnameseSentenceGate.isVietnamese == false`) **và** chứa trọn (theo ranh giới từ) một
/// cách đọc app vừa chèn — mọi cách đọc của phiên âm tiếng Nhật; cách đọc từ điển chỉ khi mọi âm của nó là âm tiết Việt
/// (mục người dùng ghi chữ tiếng Anh như "Shield" giữ đọc tiếng Anh). Ở chế độ "vi" từ tiếng Anh trong câu vẫn đọc tiếng
/// Anh theo từng từ.
///
/// Không có câu nào như vậy ⇒ **một** lượt `auto` với nguyên chữ, y như trước. Có ⇒ các câu liền nhau cùng chế độ gộp một
/// lượt; ghép lại ra đúng chữ ban đầu (khoảng trắng giữa câu đi theo câu trước) — runtime vốn đọc từng câu riêng nên tách ở
/// ranh giới câu không đổi chunk.
enum VttsLanguageRuns {
    struct Run: Sendable, Equatable {
        let text: String
        let forceVietnamese: Bool
    }

    static func split(_ text: String, japaneseReadings: [String], dictionaryReadings: [String]) -> [Run] {
        let whole = [Run(text: text, forceVietnamese: false)]
        let readings = Set(
            japaneseReadings.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                + dictionaryReadings.filter(isVietnameseSyllables)
        )
        guard !readings.isEmpty else { return whole }

        var runs: [Run] = []
        var pending = ""
        var pendingForced = false
        for sentence in VietnameseSentenceGate.sentences(of: text) {
            let forced = !VietnameseSentenceGate.isVietnamese(sentence.body)
                && readings.contains { containsWord($0, in: sentence.body) }
            if !pending.isEmpty, forced != pendingForced {
                runs.append(Run(text: pending, forceVietnamese: pendingForced))
                pending = ""
            }
            pending += sentence.body + sentence.gap
            pendingForced = forced
        }
        if !pending.isEmpty { runs.append(Run(text: pending, forceVietnamese: pendingForced)) }
        return runs.contains(where: \.forceVietnamese) ? runs : whole
    }

    /// Mọi âm (tách ở khoảng trắng / `-`) là âm tiết Việt — có dấu hoặc trong bảng âm tiết không dấu.
    private static func isVietnameseSyllables(_ reading: String) -> Bool {
        let parts = reading.split(whereSeparator: { $0.isWhitespace || $0 == "-" })
        return !parts.isEmpty && parts.allSatisfy { VietnameseWordChecker.isVietnameseWord(String($0)) }
    }

    /// `reading` xuất hiện trong `sentence` với ranh giới từ ở hai đầu (không dính chữ / số liền kề).
    private static func containsWord(_ reading: String, in sentence: String) -> Bool {
        var searchStart = sentence.startIndex
        while let found = sentence.range(of: reading, range: searchStart..<sentence.endIndex) {
            let beforeOK = found.lowerBound == sentence.startIndex || !isWordCharacter(sentence[sentence.index(before: found.lowerBound)])
            let afterOK = found.upperBound == sentence.endIndex || !isWordCharacter(sentence[found.upperBound])
            if beforeOK, afterOK { return true }
            searchStart = sentence.index(after: found.lowerBound)
        }
        return false
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }
}
