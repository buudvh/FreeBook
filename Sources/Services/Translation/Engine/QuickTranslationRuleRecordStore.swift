import Foundation

/// Canonical TXT storage for Quick Translate rules.
///
/// Mirrors `DictionaryTextFileStore`: invalid lines are ignored, duplicate keys keep the first
/// occurrence, and every write emits a clean `pattern = replacement` file.
public enum QuickTranslationRuleRecordStore {
    public struct Record: Sendable, Equatable {
        public let pattern: String
        public let replacement: String

        public init(pattern: String, replacement: String) {
            self.pattern = pattern
            self.replacement = replacement
        }
    }

    public static func parseRecords(from text: String) -> [Record] {
        let lines = split(text)
        var records: [Record] = []
        var seenPatterns = Set<String>()

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard isRuleLine(trimmed),
                  let split = QuickTranslationRuleParser.splitRuleLine(trimmed) else { continue }

            let pattern = split.pattern.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !pattern.isEmpty, seenPatterns.insert(pattern).inserted else { continue }
            let replacement = split.replacement.trimmingCharacters(in: .whitespacesAndNewlines)
            records.append(Record(pattern: pattern, replacement: replacement))
        }

        return records
    }

    public static func serialize(_ records: [Record]) -> String {
        canonicalRecords(records)
            .map { "\($0.pattern) = \($0.replacement)" }
            .joined(separator: "\n")
    }

    public static func upsert(
        pattern: String,
        replacement: String,
        in records: [Record]
    ) -> [Record] {
        let pattern = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let replacement = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty else { return canonicalRecords(records) }

        var result = canonicalRecords(records)
        if let index = result.firstIndex(where: { $0.pattern == pattern }) {
            result[index] = Record(pattern: pattern, replacement: replacement)
        } else {
            result.append(Record(pattern: pattern, replacement: replacement))
        }
        return result
    }

    /// "Thay rule cũ" ở màn sửa rule (1.3.705): `pattern = replacement` nằm **đúng dòng** của `oldPattern` (giữ thứ tự
    /// ưu tiên khi hoà), mẫu cũ mất. Mẫu mới trùng một dòng khác ⇒ dòng kia bị bỏ để bản đang sửa thắng — như lưu một
    /// mẫu đã có thì đè. Không còn dòng `oldPattern` (file vừa đổi từ đường khác) ⇒ thêm như `upsert`.
    public static func replacing(
        oldPattern: String,
        pattern: String,
        replacement: String,
        in records: [Record]
    ) -> [Record] {
        let oldPattern = oldPattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let replacement = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty else { return canonicalRecords(records) }

        var result = canonicalRecords(records)
        guard let index = result.firstIndex(where: { $0.pattern == oldPattern }) else {
            return upsert(pattern: pattern, replacement: replacement, in: result)
        }
        result[index] = Record(pattern: pattern, replacement: replacement)
        return result.enumerated()
            .filter { $0.offset == index || $0.element.pattern != pattern }
            .map(\.element)
    }

    public static func removing(pattern: String, from records: [Record]) -> [Record] {
        let pattern = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !pattern.isEmpty else { return canonicalRecords(records) }
        return canonicalRecords(records).filter { $0.pattern != pattern }
    }

    public static func merge(
        existing: [Record],
        imported: [Record],
        mode: DataImportMode
    ) -> [Record] {
        let existing = canonicalRecords(existing)
        let imported = canonicalRecords(imported)
        guard mode != .replaceAll else { return imported }

        let importedByPattern = Dictionary(uniqueKeysWithValues: imported.map { ($0.pattern, $0.replacement) })
        let existingPatterns = Set(existing.map(\.pattern))
        var result = existing.map { record in
            guard mode == .overwriteExisting,
                  let replacement = importedByPattern[record.pattern] else { return record }
            return Record(pattern: record.pattern, replacement: replacement)
        }

        for record in imported where !existingPatterns.contains(record.pattern) {
            result.append(record)
        }

        return result
    }

    public static func importPreview(
        current: String,
        imported: String
    ) -> (added: Int, overlapping: Int, machineOnly: Int) {
        let currentKeys = Set(parseRecords(from: current).map(\.pattern))
        let importedKeys = Set(parseRecords(from: imported).map(\.pattern))
        let overlapping = currentKeys.intersection(importedKeys).count
        return (
            added: importedKeys.count - overlapping,
            overlapping: overlapping,
            machineOnly: currentKeys.count - overlapping
        )
    }

    /// Số liệu toast "thêm X, cập nhật Y" sau khi nhập `imported` vào bộ đang có `current` theo `mode`: `added` = mẫu
    /// chưa có; `updated` = mẫu đã có mà vế phải **thực sự đổi** — chỉ "Gộp" mới đổi; nhập lại đúng file vừa xuất ⇒ 0.
    /// "Thay thế toàn bộ" ⇒ (số mẫu của file, 0).
    public static func importCounts(current: String, imported: String, mode: DataImportMode) -> (added: Int, updated: Int) {
        let importedRecords = parseRecords(from: imported)
        guard mode != .replaceAll else { return (importedRecords.count, 0) }
        let currentByPattern = Dictionary(
            parseRecords(from: current).map { ($0.pattern, $0.replacement) },
            uniquingKeysWith: { first, _ in first }
        )
        var added = 0
        var updated = 0
        for record in importedRecords {
            guard let old = currentByPattern[record.pattern] else {
                added += 1
                continue
            }
            if mode == .overwriteExisting, old != record.replacement { updated += 1 }
        }
        return (added, updated)
    }

    public static func validRecords(
        from records: [Record],
        scopeRank: Int
    ) -> (records: [Record], compiled: QuickTranslationRuleCompiler.Result) {
        let firstPassText = serialize(records)
        let firstPass = QuickTranslationRuleCompiler.compile(
            QuickTranslationRuleParser.parse(firstPassText),
            scopeRank: scopeRank
        )
        let valid = firstPass.rules.map { Record(pattern: $0.pattern, replacement: $0.replacement) }
        let finalText = serialize(valid)
        let finalCompiled = QuickTranslationRuleCompiler.compile(
            QuickTranslationRuleParser.parse(finalText),
            scopeRank: scopeRank
        )
        return (valid, finalCompiled)
    }

    /// Lỗi nặng của **một** rule sắp lưu từ màn Sửa rule (biên dịch riêng dòng đó theo `scopeRank` của bộ đích).
    ///
    /// Ghi file đi qua `validRecords`, vốn **lặng lẽ bỏ** dòng lỗi nặng (cần cho nhập file / khôi phục: một dòng hỏng
    /// không được chặn cả file). Lưu một rule mà không kiểm trước thì rule bị bỏ nhưng bộ vẫn ghi được ⇒ báo
    /// "Đã lưu" (anh Bửu 2026-12-15: "rule không hợp lệ không được lưu nhưng lại báo lưu thành công").
    /// `sourceLine` của lỗi luôn là 1 (dòng của bản biên dịch riêng) — đừng hiện nó như số dòng trong file.
    public static func hardIssues(pattern: String, replacement: String, scopeRank: Int) -> [QuickTranslationRuleIssue] {
        let text = serialize([Record(pattern: pattern, replacement: replacement)])
        guard !text.isEmpty else { return [] }
        return QuickTranslationRuleCompiler.compile(QuickTranslationRuleParser.parse(text), scopeRank: scopeRank)
            .issues.filter { $0.severity == .hard }
    }

    private static func canonicalRecords(_ records: [Record]) -> [Record] {
        var result: [Record] = []
        var seenPatterns = Set<String>()
        for record in records {
            let pattern = record.pattern.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !pattern.isEmpty, seenPatterns.insert(pattern).inserted else { continue }
            let replacement = record.replacement.trimmingCharacters(in: .whitespacesAndNewlines)
            result.append(Record(pattern: pattern, replacement: replacement))
        }
        return result
    }

    private static func split(_ text: String) -> [String] {
        text.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
    }

    private static func isRuleLine(_ trimmed: String) -> Bool {
        !trimmed.isEmpty
            && !trimmed.hasPrefix("#")
            && !trimmed.hasPrefix("//")
            && !trimmed.hasPrefix("===")
    }
}
