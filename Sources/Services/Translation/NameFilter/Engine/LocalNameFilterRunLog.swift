import Foundation

/// Dòng log `🔎 [LọcName] Xong…` cuối một lượt lọc name local. Giữ dạng cũ (các phần nối bằng " · ", lý do bỏ đúng tên
/// bản thử Python) và thêm phần của bản LAC: chế độ, thời gian chuẩn bị model / gắn nhãn / lọc phía LAC, số theo loại, số
/// name đã có, số hàng bước hợp + luật (e), lý do bỏ của bộ luật tách riêng ("luật bỏ"); từ 2026-11-27 thêm trạng thái
/// "Ưu tiên tên Latin" + số name có nghĩa do máy đoán ("Latin bật · đoán N"); từ 2026-11-29 thêm "Ưu tiên tên Nhật"
/// ("Nhật bật · đoán N" — số đoán gộp cả hai công tắc).
enum LocalNameFilterRunLog {
    /// Công tắc "Ưu tiên tên Latin" của lượt lọc.
    enum LatinState {
        case off
        /// Bật và có mô hình; `loose` = bật cả "Nới đoán tên Latin".
        case on(loose: Bool)
        /// Bật mà không nạp được mô hình (đã log ❌) ⇒ lọc như tắt.
        case missingModel
    }

    /// Công tắc "Ưu tiên tên Nhật" của lượt lọc.
    enum JapaneseState {
        case off
        case on
        /// Bật mà không đọc được bảng tên Nhật (đã log ❌) ⇒ lọc như tắt.
        case missingTable
    }

    static func write(
        _ report: LocalNameFilterEngine.Report,
        metrics: LocalNameFilterRun.Metrics,
        total: Int,
        hanCount: Int,
        stoppedEarly: Bool,
        usesLAC: Bool,
        taggedLines: Int,
        latin: LatinState,
        japanese: JapaneseState
    ) {
        let snapshot = report.snapshot
        let stopNote = stoppedEarly ? " (bấm Dừng)" : ""
        let unreadableNote = metrics.unreadable > 0 ? " (\(metrics.unreadable) không đọc được)" : ""
        var parts: [String] = [
            "🔎 [LọcName] Xong\(stopNote): \(metrics.processed)/\(total) chương\(unreadableNote), \(hanCount) chữ Hán",
            usesLAC ? "LAC" : "chỉ bộ luật (model tự kiểm lệch)",
            "model \(metrics.modelMs) ms",
            "đọc \(metrics.readMs) ms"
        ]
        if usesLAC { parts.append("gắn nhãn \(metrics.lacMs) ms (\(taggedLines) dòng)") }
        if metrics.nerChapters > 0 {
            parts.append("🧠 [NER] \(metrics.nerMs) ms (\(metrics.nerChapters) chương, \(metrics.nerMs / metrics.nerChapters) ms/chương)")
        }
        parts.append(contentsOf: [
            "lượt 1 \(metrics.passOneMs) ms",
            "lượt 2 \(report.passTwoMs) ms",
            "luật \(report.rulesMs) ms"
        ])
        if usesLAC { parts.append("lọc LAC \(report.lacFilterMs) ms") }
        parts.append(contentsOf: [
            "cập nhật \(metrics.updates) lần",
            "giữ \(snapshot.names.count)",
            "đã có \(snapshot.knownCount)",
            "theo loại [\(categories(snapshot))]"
        ])
        if usesLAC { parts.append("hợp \(report.unionAdded) · (e) \(report.rescued) · tách tên \(report.givenAdded)") }
        parts.append("bỏ [\(joined(snapshot.droppedByReason))]")
        if let ruleDropped = report.ruleDroppedByReason { parts.append("luật bỏ [\(joined(ruleDropped))]") }
        parts.append("danh xưng \(report.titleCount)")
        var guesses = false
        switch latin {
        case .off:
            break
        case .on(let loose):
            parts.append("Latin bật\(loose ? " (nới)" : "")")
            guesses = true
        case .missingModel:
            parts.append("Latin bật nhưng thiếu mô hình")
        }
        switch japanese {
        case .off:
            break
        case .on:
            parts.append("Nhật bật")
            guesses = true
        case .missingTable:
            parts.append("Nhật bật nhưng thiếu bảng")
        }
        if guesses {
            let guessed = snapshot.names.reduce(0) { $0 + ($1.isGuessedMeaning ? 1 : 0) }
            parts.append("đoán \(guessed)")
        }
        AppLogger.shared.log(parts.joined(separator: " · "))
    }

    private static func categories(_ snapshot: LocalNameFilter.Snapshot) -> String {
        var counts: [LocalNameFilter.Category: Int] = [:]
        for name in snapshot.names { counts[name.category, default: 0] += 1 }
        return LocalNameFilter.Category.allCases
            .compactMap { category in counts[category].map { "\(category.label)=\($0)" } }
            .joined(separator: ", ")
    }

    private static func joined(_ reasons: [String: Int]) -> String {
        reasons
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ", ")
    }
}
