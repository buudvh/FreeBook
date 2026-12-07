import Foundation

/// Danh sách hiệu lực của một truyện + thêm / sửa / xoá theo **phạm vi** R (Riêng truyện) | C (Chung) — 2026-11-28, plan
/// "Tiền tố hậu tố riêng truyện" mục B4–B6 (mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M3–M6).
///
/// Mục Chung là lớp bản gốc + sửa đổi của chính store này (`entries()`, `save` / `delete` không có `bookId`); mục Riêng ở
/// `bookStore` (`LocalNameFilterBookAffixStore`). Từ 2026-12-07 mỗi Phân loại một danh sách ở cả hai phạm vi: một mục được
/// định danh bằng chữ + loại (`ItemKey`). Cùng chữ cùng loại ở hai phạm vi được phép — bản Riêng thắng ở danh sách hiệu
/// lực; lưu chữ đã có trong cùng phạm vi + cùng loại ⇒ **cập nhật** mục đó, không chặn.
extension LocalNameFilterAffixListStore {
    /// Phạm vi của một mục.
    enum Scope: String, Sendable, CaseIterable {
        /// Riêng truyện (R) — chỉ truyện đang mở.
        case book
        /// Chung (C) — mọi truyện.
        case common
    }

    /// Một mục đang sửa: chữ Hán + loại + phạm vi hiện tại.
    struct ScopedKey: Equatable, Sendable {
        let key: String
        let kind: Kind
        let scope: Scope

        var item: ItemKey { ItemKey(key: key, kind: kind) }
    }

    /// Danh sách hiệu lực của truyện, đúng dạng bộ lọc dùng: mục Riêng rồi mục Chung **không trùng chữ + loại** với mục
    /// Riêng nào — mỗi (chữ, loại) đúng một mục, bản Riêng thắng (mọi chỗ tiêu thụ lấy mục đầu theo chữ trong bảng của
    /// từng loại, nên không được để sót bản Chung cùng chữ cùng loại). `bookId` rỗng ⇒ chỉ Chung.
    func effective(bookId: String) -> [LocalNameFilter.Suffix] {
        let book = bookStore.affixes(bookId: bookId)
        let common = entries().map(\.suffix)
        guard !book.isEmpty else { return common }
        let bookItems = Set(book.map { ItemKey(key: $0.key, kind: $0.kind) })
        return book + common.filter { !bookItems.contains(ItemKey(key: $0.key, kind: $0.kind)) }
    }

    /// Mục đang có ở phạm vi `scope`, chữ `key`, loại `kind` (`nil` = chưa có) — lưu vào đó là **cập nhật** nghĩa + vị trí.
    func existingEntry(key: String, kind: Kind, scope: Scope, bookId: String) -> Entry? {
        switch scope {
        case .common: return existingEntry(key: key, kind: kind)
        case .book: return bookStore.entry(bookId: bookId, key: key, kind: kind)
        }
    }

    /// Luật khoá ở phạm vi đích (1–6 chữ Hán; Riêng cần có truyện). Không còn lỗi trùng.
    func keyError(_ key: String, scope: Scope, bookId: String) -> String? {
        switch scope {
        case .common: return keyError(key)
        case .book: return bookStore.keyError(key, bookId: bookId)
        }
    }

    /// Thêm / sửa một mục ở phạm vi `scope`, danh sách loại `kind`. `original` = mục đang sửa (`nil` khi thêm mới):
    /// - cùng phạm vi ⇒ như `save` của phạm vi đó (đổi chữ / đổi loại = bỏ mục cũ; chữ đã có trong danh sách đích ⇒ cập
    ///   nhật mục đó);
    /// - **C → R** (anh Bửu chốt 2026-11-28, mockup bản 3) ⇒ **tạo / cập nhật bản riêng** cho truyện `bookId`; mục Chung
    ///   giữ nguyên cho truyện khác (ở truyện này bản riêng che nó nếu cùng chữ cùng loại);
    /// - **R → C** ⇒ ghi lên danh sách Chung (Chung đã có chữ đó cùng loại ⇒ **ghi đè** nghĩa / vị trí của mục Chung) rồi
    ///   xoá bản riêng `original` của truyện.
    ///
    /// `nil` = đã lưu; chuỗi = lỗi. Kiểm / ghi đích lỗi ⇒ không đổi gì. R → C ghi Chung xong mà xoá bản riêng lỗi ⇒ trả lỗi,
    /// mục có ở cả hai phạm vi (không mất dữ liệu).
    @discardableResult
    func save(
        key rawKey: String,
        meaning: String,
        kind: Kind,
        position: LocalNameFilter.MeaningPosition,
        scope: Scope,
        bookId: String,
        original: ScopedKey?
    ) -> String? {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        // Cùng phạm vi ⇒ store của phạm vi đó tự bỏ mục cũ; khác phạm vi ⇒ đích thêm / cập nhật như mục mới.
        let replacing = original?.scope == scope ? original?.item : nil
        let saveError: String?
        switch scope {
        case .common:
            saveError = save(key: key, meaning: meaning, kind: kind, position: position, replacing: replacing)
        case .book:
            saveError = bookStore.save(bookId: bookId, key: key, meaning: meaning, kind: kind, position: position,
                                       replacing: replacing)
        }
        if let saveError { return saveError }
        // Chỉ R → C bỏ bản cũ; C → R giữ mục Chung cho truyện khác.
        guard let original, original.scope == .book, scope == .common else { return nil }
        return bookStore.delete(bookId: bookId, key: original.key, kind: original.kind)
    }

    /// Xoá một mục ở phạm vi `scope`: Chung ⇒ `delete(key:kind:)` (mục gốc đánh dấu đã xoá, mọi truyện); Riêng ⇒ chỉ truyện
    /// `bookId`. `nil` = xong; chuỗi = lỗi.
    @discardableResult
    func delete(key: String, kind: Kind, scope: Scope, bookId: String) -> String? {
        switch scope {
        case .common: return delete(key: key, kind: kind)
        case .book: return bookStore.delete(bookId: bookId, key: key, kind: kind)
        }
    }
}
