import SwiftUI

/// Chữ **đã có** trong danh sách của Loại đang chọn (2026-12-07 — mỗi Phân loại một danh sách, lưu lại chữ đã có là cập
/// nhật nghĩa + vị trí, không chặn): tra mục, dòng cam ở dòng trạng thái của màn Sửa từ, hộp hỏi ghi đè khi đưa mục riêng
/// lên Chung. Tách file để màn chính dưới 400 dòng.
extension LocalNameFilterSuffixEditorSheet {
    typealias ItemKey = LocalNameFilterSuffixEntry.ItemKey

    /// Mục đang có của chữ `key` loại `kind` ở phạm vi `scope` (Riêng ⇒ danh sách riêng của truyện).
    func entry(for key: String, kind: Kind, in scope: Scope) -> Entry? {
        flavor.store.existingEntry(key: key, kind: kind, scope: scope, bookId: bookId ?? "")
    }

    /// Dòng cam của màn Sửa từ khi chữ `key` đã có trong danh sách của Loại đang chọn: "Đã có 宫 ở Nhân danh — lưu sẽ cập
    /// nhật nghĩa, vị trí". `replacing` = khoá đang sửa của màn Sửa từ. `nil` = chưa có, hoặc đang sửa đúng mục đó.
    func existingNotice(key: String, replacing: String?) -> String? {
        guard !key.isEmpty, flavor.store.keyError(key) == nil else { return nil }
        let kindLabel = LocalNameFilterSuffixRow.kindLabel(kind)
        if asksScopeOnSave {
            // Thêm mới có truyện: hộp chọn nơi lưu ghi rõ từng phạm vi.
            let inBook = entry(for: key, kind: kind, in: .book) != nil
            let inCommon = entry(for: key, kind: kind, in: .common) != nil
            switch (inBook, inCommon) {
            case (true, true): return "Đã có \(key) ở \(kindLabel) riêng và chung — lưu sẽ cập nhật"
            case (true, false): return "Đã có \(key) ở \(kindLabel) riêng — lưu riêng sẽ cập nhật"
            case (false, true): return "Đã có \(key) ở \(kindLabel) chung — lưu chung sẽ cập nhật"
            case (false, false): return nil
            }
        }
        let target: Scope = bookId == nil ? .common : scope
        guard entry(for: key, kind: kind, in: target) != nil else { return nil }
        let place = bookId == nil ? kindLabel : "\(kindLabel) \(target == .book ? "riêng" : "chung")"
        if let original = scopedOriginal(replacing) {
            // Đang sửa đúng mục đó ⇒ cập nhật thường, không cần báo.
            if original.item == ItemKey(key: key, kind: kind), original.scope == target { return nil }
            if original.scope == .book, target == .common { return "Đã có \(key) ở \(place) — sẽ hỏi trước khi ghi đè" }
            if original.scope == target { return "Đã có \(key) ở \(place) — sẽ cập nhật mục đó, bỏ mục đang sửa" }
        }
        return "Đã có \(key) ở \(place) — lưu sẽ cập nhật nghĩa, vị trí"
    }

    // MARK: - Ghi đè Chung khi đưa mục riêng lên

    /// R → C (sửa mục riêng, đưa lên Chung) mà Chung đã có chữ đó cùng loại ⇒ lõi sẽ ghi đè mục Chung cho mọi truyện: hỏi
    /// trước.
    func needsOverwriteConfirmation(_ request: SaveRequest) -> Bool {
        guard bookId != nil, request.scope == .common, request.original?.scope == .book else { return false }
        return entry(for: request.key, kind: request.kind, in: .common) != nil
    }

    var overwriteTitle: String {
        "Ghi đè \(flavor.lowercasedNoun) chung \(pendingOverwrite?.key ?? "")?"
    }

    func overwriteMessage(for request: SaveRequest) -> String {
        let current = entry(for: request.key, kind: request.kind, in: .common).map {
            " (\($0.meaning) · \(LocalNameFilterSuffixRow.kindLabel($0.kind)))"
        } ?? ""
        return "Danh sách chung đã có \(request.key)\(current). Đưa lên Chung sẽ thay mục đó cho mọi truyện, "
            + "rồi xoá bản riêng của truyện này."
    }

    func confirmOverwrite(_ request: SaveRequest) {
        pendingOverwrite = nil
        if let error = onSave(request) {
            ToastManager.shared.show(message: error, type: .error)
        } else {
            sheetActions.close(fallback: dismiss)
        }
    }
}
