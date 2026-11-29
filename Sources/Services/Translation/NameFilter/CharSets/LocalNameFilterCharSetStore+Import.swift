import Foundation

/// "Nhập file" / "Xuất file" của bộ chữ (1.3.1167) — một bộ (màn của bộ đó) hoặc mọi bộ (trang "Bộ chữ của luật").
///
/// **Định dạng một bộ**: dòng `#` là chú thích, dòng trống bỏ, BOM đầu file bỏ; mỗi dòng một mục. Bộ một-chữ đọc **mọi chữ
/// Hán** trên dòng (dán cả chuỗi 朝处众 được); bộ cụm chữ mỗi dòng một cụm; bộ đuôi dò mỗi dòng `chữ|loại` (loại = place /
/// sect / term / person) hoặc đúng dòng của file Hậu tố `chữ=nghĩa|loại|vị trí[|off]` (dòng `|off` bỏ qua).
///
/// **Định dạng mọi bộ**: các đoạn `[TÊN_PYTHON]` (`LocalNameFilterCharSetID.pythonName`, dòng sau đó tới đoạn kế là mục của
/// bộ) — bản tham chiếu Python đọc file này qua env `CHARSETS=<file>`. Nhập mọi bộ chỉ đụng bộ có đoạn trong file; đoạn lạ
/// bỏ qua.
///
/// Ba cách nhập như các danh sách khác (`LocalNameFilterListImport.merge`): Gộp, Chỉ thêm key mới (khoá = chữ; đuôi dò so
/// theo chữ nên Gộp đổi được loại), Thay thế toàn bộ. File không có mục hợp lệ ⇒ lỗi, không ghi gì.
extension LocalNameFilterCharSetStore {
    typealias Outcome = LocalNameFilterListImport.Outcome
    typealias Failure = LocalNameFilterListImport.Failure

    /// Các mục đọc được của một bộ + số dòng sai.
    struct ParsedEntries: Sendable {
        var entries: [String] = []
        var skipped = 0
    }

    // MARK: - Đọc

    /// Đọc nội dung các dòng của một bộ (không I/O). Mục lặp lại trong file chỉ lấy lần đầu.
    static func parse<Lines: Sequence>(_ lines: Lines, for id: ID) -> ParsedEntries where Lines.Element == String {
        var parsed = ParsedEntries()
        var seen = Set<String>()
        func append(_ entry: String) {
            if seen.insert(matchKey(entry, in: id)).inserted { parsed.entries.append(entry) }
        }
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            switch id.unit {
            case .character:
                let chars = line.unicodeScalars.filter { LocalNameFilterRules.isLACHan($0.value) }
                guard !chars.isEmpty else {
                    parsed.skipped += 1
                    continue
                }
                chars.forEach { append(String($0)) }
            case .word:
                guard formatError(line, in: id) == nil else {
                    parsed.skipped += 1
                    continue
                }
                append(line)
            case .detectionSuffix:
                guard let entry = detectionEntry(fromLine: line) else {
                    parsed.skipped += 1
                    continue
                }
                // Dòng `|off` của file Hậu tố: không dùng để dò, bỏ (không tính là lỗi).
                if entry.isEmpty { continue }
                append(entry)
            }
        }
        return parsed
    }

    /// `chữ|loại` hoặc dòng file Hậu tố ⇒ mục đuôi dò; dòng `|off` ⇒ chuỗi rỗng; sai ⇒ `nil`.
    private static func detectionEntry(fromLine line: String) -> String? {
        if line.contains("=") {
            guard let suffixLine = LocalNameFilterSuffixListParser.parse(line).lines.first else { return nil }
            guard suffixLine.isDetectable else { return "" }
            let entry = detectionEntry(key: suffixLine.key, kind: suffixLine.value.kind)
            return formatError(entry, in: .detectionSuffixes) == nil ? entry : nil
        }
        return formatError(line, in: .detectionSuffixes) == nil ? line : nil
    }

    private static func readLines(at url: URL) -> [String]? {
        guard let text = (try? String(contentsOf: url, encoding: .utf8)) ?? (try? String(contentsOf: url, encoding: .utf16))
        else { return nil }
        let body = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        return body.components(separatedBy: .newlines)
    }

    // MARK: - Nhập

    /// Nhập file vào một bộ.
    func importFile(at url: URL, mode: DataImportMode, into id: ID) -> Result<Outcome, Failure> {
        guard let lines = Self.readLines(at: url) else { return .failure(.unreadable) }
        let parsed = Self.parse(lines, for: id)
        guard !parsed.entries.isEmpty else { return .failure(.noValidLine(unit: id.unitNoun, skipped: parsed.skipped)) }
        return .success(apply(parsed, to: id, mode: mode))
    }

    /// Nhập file "mọi bộ" (các đoạn `[TÊN_PYTHON]`).
    func importAll(at url: URL, mode: DataImportMode) -> Result<Outcome, Failure> {
        guard let lines = Self.readLines(at: url) else { return .failure(.unreadable) }
        let byPythonName = Dictionary(uniqueKeysWithValues: ID.allCases.map { ($0.pythonName, $0) })
        var sections: [(ID, [String])] = []
        var current: ID?
        var skipped = 0
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("["), let close = line.firstIndex(of: "]") {
                let name = String(line[line.index(after: line.startIndex)..<close]).trimmingCharacters(in: .whitespaces)
                current = byPythonName[name]
                if let current { sections.append((current, [])) }
                continue
            }
            if current != nil, !sections.isEmpty {
                sections[sections.count - 1].1.append(line)
            } else if !line.isEmpty, !line.hasPrefix("#") {
                skipped += 1
            }
        }
        var added = 0, updated = 0, removed = 0
        var touched = 0
        for (id, sectionLines) in sections {
            let parsed = Self.parse(sectionLines, for: id)
            skipped += parsed.skipped
            guard !parsed.entries.isEmpty else { continue }
            let outcome = apply(parsed, to: id, mode: mode)
            added += outcome.added
            updated += outcome.updated
            removed += outcome.removed
            touched += 1
        }
        guard touched > 0 else { return .failure(.noValidLine(unit: "bộ chữ", skipped: skipped)) }
        return .success(Outcome(added: added, updated: updated, removed: removed, skipped: skipped))
    }

    private func apply(_ parsed: ParsedEntries, to id: ID, mode: DataImportMode) -> Outcome {
        let merged = LocalNameFilterListImport.merge(
            current: entries(id), imported: parsed.entries, mode: mode
        ) { Self.matchKey($0, in: id) }
        setEntries(Array(merged.items.prefix(Self.maxCount)), for: id)
        return merged.outcome(skipped: parsed.skipped)
    }

    // MARK: - Xuất

    /// Nội dung file của một bộ: dòng đầu chú thích, rồi mỗi dòng một mục.
    func exportContent(_ id: ID, date: Date = Date()) -> String {
        let list = entries(id)
        let state = isModified(id) ? "đã sửa" : "bản gốc"
        return "# \(id.title) · \(list.count) \(id.unitNoun) · \(state) · xuất \(Self.timestamp(date))\n"
            + list.joined(separator: "\n") + "\n"
    }

    /// Nội dung file mọi bộ (đoạn `[TÊN_PYTHON]`).
    func exportAllContent(date: Date = Date()) -> String {
        var text = "# Bộ chữ của luật lọc name · \(ID.allCases.count) bộ · \(modifiedCount()) bộ đã sửa · xuất \(Self.timestamp(date))\n"
        for id in ID.allCases {
            text += "\n[\(id.pythonName)]\n# \(id.title)\(isModified(id) ? " · đã sửa" : "")\n"
            text += entries(id).joined(separator: "\n") + "\n"
        }
        return text
    }

    private static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMddHHmmss"
        return formatter.string(from: date)
    }
}
