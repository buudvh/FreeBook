import Foundation

/// **"Nhập file"** của màn Hậu tố / Tiền tố (ngăn kéo `…`, anh Bửu 2026-11-28) — nhập vào đúng danh sách của chip phạm vi
/// đang chọn. File cùng định dạng "Xuất file" (`chữ Hán=nghĩa|loại|vị trí[|off]`), đọc + kiểm bằng
/// `LocalNameFilterSuffixListParser` (`LocalNameFilterListImport.affixFile`). Một lần nhập = **một** lần ghi `UserDefaults`.
///
/// Mỗi dòng vào danh sách của **loại ghi trong dòng** (2026-12-07, mỗi Phân loại một danh sách). Danh sách **Chung** là
/// "file gốc trong bundle + lớp sửa đổi" ⇒ ba chế độ trộn trên lớp sửa đổi của từng loại
/// (`LocalNameFilterSuffixOverrides.importLines`): "Thay thế toàn bộ" đưa mục gốc vắng trong file vào `removed`, mục trùng
/// y bản gốc không ghi vào `entries`. Danh sách **Riêng truyện** là mảng ⇒ `LocalNameFilterBookAffixStore.importFile`.
///
/// Không đi vào bộ dịch ⇒ nhập xong không dọn cache dịch / báo rule đổi. Store không phát thay đổi ⇒ màn tự đọc lại.
extension LocalNameFilterAffixListStore {
    /// Nhập file vào danh sách của phạm vi `scope` (`bookId` chỉ dùng khi `scope == .book`). File không đọc được / không
    /// có dòng hợp lệ / không ghi được ⇒ `.failure`, danh sách giữ nguyên.
    func importFile(
        at url: URL,
        mode: DataImportMode,
        scope: Scope,
        bookId: String
    ) -> LocalNameFilterListImport.ImportResult {
        switch scope {
        case .common: return importFile(at: url, mode: mode)
        case .book: return bookStore.importFile(at: url, mode: mode, bookId: bookId)
        }
    }

    /// Nhập file vào danh sách **Chung** (mọi truyện).
    func importFile(at url: URL, mode: DataImportMode) -> LocalNameFilterListImport.ImportResult {
        let file: LocalNameFilterListImport.AffixFile
        switch LocalNameFilterListImport.affixFile(at: url, noun: noun) {
        case .success(let parsed): file = parsed
        case .failure(let failure): return .failure(failure)
        }

        // Mỗi dòng vào danh sách của loại ghi trong dòng (2026-12-07: mỗi Phân loại một danh sách). "Thay thế toàn bộ" thay
        // cả bốn danh sách — loại không có dòng nào trong file thành rỗng.
        let before = currentLists()
        var lists = before
        let linesByKind = Dictionary(grouping: file.lines, by: \.value.kind)
        var added = 0
        var updated = 0
        var removed = 0
        for kind in Kind.allCases {
            let lines = linesByKind[kind] ?? []
            guard !lines.isEmpty || mode == .replaceAll,
                  let counts = lists[kind]?.importLines(lines, mode: mode, base: kindBase(kind)) else { continue }
            added += counts.added
            updated += counts.updated
            removed += counts.removed
        }
        // File trùng y danh sách đang có ⇒ không có gì để ghi.
        if let error = write(lists, comparedTo: before) {
            return .failure(LocalNameFilterListImport.Failure(message: error))
        }
        return .success(LocalNameFilterListImport.Outcome(
            added: added, updated: updated, removed: removed, skipped: file.skipped
        ))
    }
}
