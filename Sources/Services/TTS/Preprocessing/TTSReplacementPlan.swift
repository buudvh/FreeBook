import Foundation

/// Bộ luật thay thế TTS đã dựng sẵn cho một tầng (chung, hoặc riêng truyện đã gộp với chung) — 1.3.920.
///
/// Chạy **hai lượt** (anh Bửu chốt 2026-11-14):
/// 1. **Từ** — token từ của chữ gốc **bằng đúng** mẫu một luật chữ ⇒ thay cả token, **không phân biệt hoa thường**
///    (1.3.978, `TTSReplacementRule.matchKey`): `sasuke` thay cả "Sasuke" đầu câu. `Hà` thay "Hà Nội" nhưng không đụng
///    "Hàn"; `Kamar` không khớp gì trong "Kamar-Taj".
/// 2. **Ký hiệu** — token hoá **lại** kết quả lượt 1; trong từng token ký hiệu quét trái → phải, mỗi vị trí chọn
///    mẫu **dài nhất** khớp (`....` thắng `...`). Từ — kể cả từ lượt 1 vừa sinh ra, vd `Ca-ma` — không bao giờ bị
///    luật ký hiệu chạm; ký hiệu do luật chữ sinh ra (vd `Shield (tổ chức)`) vẫn được dọn.
///
/// Trong mỗi lượt kết quả không bị quét lại, nên thứ tự luật trong danh sách **không** ảnh hưởng kết quả.
///
/// **Luật cụm** (1.3.1213, anh Bửu: "cho thay thế tts áp dụng khoảng rộng hơn thay vì chỉ token … có thể thay thế với nhiều
/// từ, có khoảng trắng, dấu ở giữa" — để thay thế không còn trùng việc với từ điển phiên âm): mẫu nhiều token ("Hàn Lập",
/// "Mr. Smith", "Taj,") chạy ở **lượt 0**, trước hai lượt trên: chuỗi token liên tiếp của chữ **trùng** chuỗi token của mẫu
/// — từ so `matchKey` (không phân biệt hoa thường), mọi khoảng trắng coi như nhau, ký hiệu đúng nguyên văn — ⇒ thay cả
/// chuỗi; chỉ khớp **trọn token** ("Kamar" vẫn không khớp trong "Kamar-Taj"), cụm **nhiều token hơn** thắng. Chữ cụm vừa
/// sinh ra **không** bị luật từ / ký hiệu thay tiếp; phần còn lại đi hai lượt cũ. Mẫu có khoảng trắng ở đầu / cuối bị bỏ
/// qua (`TTSReplacementRuleValidator` báo lỗi).
struct TTSReplacementPlan: Sendable {
    private struct SymbolRule: Sendable {
        let pattern: [Character]
        let replacement: String
    }

    private struct PhraseRule: Sendable {
        let keys: [String]
        let replacement: String
    }

    private var wordMap: [String: String] = [:]
    /// Luật ký hiệu theo ký tự đầu, mỗi nhóm xếp dài → ngắn để lấy mẫu dài nhất trước.
    private var symbolIndex: [Character: [SymbolRule]] = [:]
    /// Luật cụm theo khoá token đầu, mỗi nhóm xếp nhiều token → ít token.
    private var phraseIndex: [String: [PhraseRule]] = [:]

    static let empty = TTSReplacementPlan()

    var isEmpty: Bool { wordMap.isEmpty && symbolIndex.isEmpty && phraseIndex.isEmpty }

    /// Khoá so một token của luật cụm: từ ⇒ `matchKey`, ký hiệu ⇒ nguyên văn, khoảng trắng ⇒ một khoá chung.
    private static func phraseKey(_ token: TTSReplacementTokenizer.Token) -> String {
        switch token.kind {
        case .word: return "w|" + TTSReplacementRule.matchKey(for: token.text)
        case .symbol: return "y|" + token.text
        case .space: return " "
        }
    }

    /// Lọc `isEnabled`, bỏ luật sai. Trùng mẫu (không phân biệt hoa thường) thì luật **đứng trước** thắng — tầng riêng đứng trước tầng chung
    /// trong `mergedRules`, còn trong một tầng `addRule` / màn Sửa đã đè theo mẫu.
    static func compile(_ rules: [TTSReplacementRule]) -> TTSReplacementPlan {
        var plan = TTSReplacementPlan()
        var seenSymbols: Set<String> = []
        var seenPhrases: Set<[String]> = []
        for rule in rules where rule.isEnabled {
            guard let token = TTSReplacementTokenizer.singleToken(rule.pattern) else {
                let tokens = TTSReplacementTokenizer.tokens(in: rule.pattern)
                guard tokens.count > 1, tokens.first?.kind != .space, tokens.last?.kind != .space else { continue }
                let keys = tokens.map(phraseKey)
                guard seenPhrases.insert(keys).inserted else { continue }
                plan.phraseIndex[keys[0], default: []].append(PhraseRule(keys: keys, replacement: rule.replacement))
                continue
            }
            switch token.kind {
            case .word:
                let key = TTSReplacementRule.matchKey(for: token.text)
                if plan.wordMap[key] == nil {
                    plan.wordMap[key] = rule.replacement
                }
            case .symbol:
                guard seenSymbols.insert(token.text).inserted, let first = token.text.first else { continue }
                plan.symbolIndex[first, default: []].append(
                    SymbolRule(pattern: Array(token.text), replacement: rule.replacement)
                )
            case .space:
                continue
            }
        }
        plan.symbolIndex = plan.symbolIndex.mapValues { group in
            group.sorted { $0.pattern.count > $1.pattern.count }
        }
        plan.phraseIndex = plan.phraseIndex.mapValues { group in
            group.sorted { $0.keys.count > $1.keys.count }
        }
        return plan
    }

    func apply(to text: String) -> String {
        guard !text.isEmpty, !isEmpty else { return text }
        guard !phraseIndex.isEmpty else { return replacingTokens(in: text) }
        return replacingPhrases(in: text)
    }

    /// Hai lượt từ → ký hiệu trên một đoạn chữ (cắt đúng ranh giới token nên token hoá riêng đoạn vẫn ra cùng token).
    private func replacingTokens(in text: String) -> String {
        guard !text.isEmpty else { return text }
        let afterWords = wordMap.isEmpty ? text : replacingWords(in: text)
        return symbolIndex.isEmpty ? afterWords : replacingSymbols(in: afterWords)
    }

    // MARK: - Lượt 0: cụm

    private func replacingPhrases(in text: String) -> String {
        let tokens = TTSReplacementTokenizer.tokens(in: text)
        let keys = tokens.map(Self.phraseKey)
        var output = ""
        output.reserveCapacity(text.utf8.count)
        var pending = ""
        var index = 0
        while index < tokens.count {
            if let rule = longestPhraseRule(at: index, keys: keys) {
                output += replacingTokens(in: pending)
                pending = ""
                output += rule.replacement
                index += rule.keys.count
            } else {
                pending += tokens[index].text
                index += 1
            }
        }
        output += replacingTokens(in: pending)
        return output
    }

    private func longestPhraseRule(at index: Int, keys: [String]) -> PhraseRule? {
        guard let candidates = phraseIndex[keys[index]] else { return nil }
        for rule in candidates where index + rule.keys.count <= keys.count {
            if keys[index..<(index + rule.keys.count)].elementsEqual(rule.keys) {
                return rule
            }
        }
        return nil
    }

    // MARK: - Lượt 1: từ

    private func replacingWords(in text: String) -> String {
        var output = ""
        output.reserveCapacity(text.utf8.count)
        for token in TTSReplacementTokenizer.tokens(in: text) {
            if token.kind == .word, let replacement = wordMap[TTSReplacementRule.matchKey(for: token.text)] {
                output += replacement
            } else {
                output += token.text
            }
        }
        return output
    }

    // MARK: - Lượt 2: ký hiệu

    private func replacingSymbols(in text: String) -> String {
        var output = ""
        output.reserveCapacity(text.utf8.count)
        for token in TTSReplacementTokenizer.tokens(in: text) {
            guard token.kind == .symbol else {
                output += token.text
                continue
            }
            let characters = Array(token.text)
            var index = 0
            while index < characters.count {
                if let rule = longestSymbolRule(at: index, in: characters) {
                    output += rule.replacement
                    index += rule.pattern.count
                } else {
                    output.append(characters[index])
                    index += 1
                }
            }
        }
        return output
    }

    private func longestSymbolRule(at index: Int, in characters: [Character]) -> SymbolRule? {
        guard let candidates = symbolIndex[characters[index]] else { return nil }
        for rule in candidates where index + rule.pattern.count <= characters.count {
            if characters[index..<(index + rule.pattern.count)].elementsEqual(rule.pattern) {
                return rule
            }
        }
        return nil
    }
}
