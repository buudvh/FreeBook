import Foundation

/// Đọc + chuẩn hoá một khối chương đã tải cho lượt lọc name local — cùng cách `AINameScanTextLoader`: **một** lần gọi actor
/// `BookBinManager.readChapterContents` (một `FileHandle`) mỗi khối, chuẩn hoá song song tối đa 4 luồng bằng
/// `ChineseTextPipeline.normalizeChapter` (lọc trên đúng chữ Reader hiện: phồn → giản theo truyện, cả khi tắt dịch),
/// giữ đúng thứ tự chương.
enum LocalNameFilterChapterReader {
    struct Chunk: Sendable {
        /// Đúng thứ tự khối; `nil` = chương đọc hỏng.
        let texts: [String?]
        /// Lỗi mở file `.bin` (cả khối hỏng) — để log một lần.
        let failure: String?
    }

    private static let maxNormalizeWidth = 4

    static func read(bookId: String, chapters: [StoredChapterSnapshot], convertsTraditional: Bool) async -> Chunk {
        guard !chapters.isEmpty else { return Chunk(texts: [], failure: nil) }
        let raws: [String?]
        var failure: String?
        do {
            raws = try await BookBinManager.shared.readChapterContents(
                bookId: bookId,
                ranges: chapters.map { (offset: $0.offset, length: $0.length) }
            )
        } catch {
            failure = error.localizedDescription
            raws = Array(repeating: nil, count: chapters.count)
        }
        if Task.isCancelled { return Chunk(texts: raws, failure: failure) }
        return Chunk(texts: await normalizeConcurrently(raws, convertsTraditional: convertsTraditional), failure: failure)
    }

    /// Như `AINameScanTextLoader.normalizeConcurrently` (bản đó `private`): tối đa `min(4, số lõi)` việc cùng lúc.
    private static func normalizeConcurrently(_ raws: [String?], convertsTraditional: Bool) async -> [String?] {
        let width = max(1, min(maxNormalizeWidth, ProcessInfo.processInfo.activeProcessorCount))
        return await withTaskGroup(of: (Int, String?).self, returning: [String?].self) { group in
            var results = [String?](repeating: nil, count: raws.count)
            var next = 0
            while next < min(width, raws.count) {
                let position = next
                let raw = raws[position]
                group.addTask {
                    (position, raw.map { prepared($0, convertsTraditional: convertsTraditional) })
                }
                next += 1
            }
            while let finished = await group.next() {
                results[finished.0] = finished.1
                guard next < raws.count else { continue }
                let nextPosition = next
                let raw = raws[nextPosition]
                group.addTask {
                    (nextPosition, raw.map { prepared($0, convertsTraditional: convertsTraditional) })
                }
                next += 1
            }
            return results
        }
    }

    /// Chữ chương cho cả hai bộ (gắn nhãn LAC và bộ luật): chuẩn hoá như Reader rồi bỏ dòng lỗi mã hoá.
    private static func prepared(_ raw: String, convertsTraditional: Bool) -> String {
        removingGarbledLines(ChineseTextPipeline.normalizeChapter(raw, converts: convertsTraditional).content)
    }

    /// Đợt 9 (M1, `is_garbled` của `lacpipe.py` / `lac_tokens.py`): bỏ dòng có ≥ 2 chữ 锛 / 銆 — chữ UTF-8 bị đọc nhầm kiểu GBK
    /// (锛 = "，", 銆 = "、" / "。"); truyện tải về có chương hỏng kiểu này sinh rác 銆銆, 鑳界, 璧峰, 纴旋村. Chữ thường hầu như
    /// không có hai chữ này (11 truyện đo: 0 dòng). Không dòng nào bị bỏ ⇒ trả nguyên chuỗi.
    static func removingGarbledLines(_ text: String) -> String {
        guard text.unicodeScalars.contains(where: { garbledScalars.contains($0.value) }) else { return text }
        var kept: [Substring] = []
        var removed = false
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "\n" || $0 == "\r\n" || $0 == "\r" }) {
            var hits = 0
            for scalar in line.unicodeScalars where garbledScalars.contains(scalar.value) { hits += 1 }
            if hits >= garbledMinHits {
                removed = true
            } else {
                kept.append(line)
            }
        }
        return removed ? kept.joined(separator: "\n") : text
    }

    /// 锛 (U+951B), 銆 (U+9286).
    private static let garbledScalars: Set<UInt32> = [0x951B, 0x9286]
    private static let garbledMinHits = 2
}
