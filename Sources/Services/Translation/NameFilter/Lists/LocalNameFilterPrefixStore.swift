import Foundation

/// Chủ dữ liệu danh sách **"Tiền tố"** của Lọc name local (plan `Docs/Plans/2026-11-27-phan-loai-name.md` L7 / L10, dùng
/// chung mọi truyện) — cùng bộ máy với danh sách "Hậu tố" (`LocalNameFilterAffixListStore`), cùng dạng dòng
/// `chữ Hán=nghĩa|loại|vị trí`, cùng kiểu mục `LocalNameFilterSuffixEntry` / `LocalNameFilter.Suffix`.
///
/// - **Bản gốc**: `NameFilterPrefixes.txt` trong bundle (`老=lão|person|before`, `小=tiểu|person|before`).
/// - **Lớp riêng**: mỗi Phân loại một khoá `UserDefaults` `localNameFilterPrefixOverrides` + tên loại (2026-12-07; khoá vắng
///   = bản gốc; chữ thường ⇒ Backup tự gói); khoá không tên loại là dữ liệu cũ, tự tách khi đọc.
///
/// **Chỉ để ghép nghĩa** (không dò, không đổi loại): `allPrefixes()` ⇒ `LocalNameFilter.Configuration.prefixes`. Mảnh tên mở
/// đầu bằng một tiền tố **đúng loại** của name (2026-12-07 — trước là cùng nhóm người / không phải người), phần sau
/// ≥ 2 chữ ra tên Latin ⇒ "nghĩa tiền tố + tên" theo vị trí (老尼尔 ⇒ "lão Neil") — `LocalNameFilterProperNames`. Khoá 1–6
/// chữ Hán; tiền tố mới mặc định "Trước tên".
final class LocalNameFilterPrefixStore: LocalNameFilterAffixListStore {
    static let shared = LocalNameFilterPrefixStore()

    /// Khoá gốc (chữ thường để `BackupSettingsArchiver` tự sao lưu) — khoá cũ một danh sách; khoá từng loại = khoá này +
    /// tên loại (`defaultsKey(for:)`).
    static let userDefaultsKey = "localNameFilterPrefixOverrides"
    /// Tên file gốc trong bundle (XcodeGen làm phẳng thư mục ⇒ tên phải duy nhất trong cả app).
    static let bundledResourceName = "NameFilterPrefixes"

    private init() {
        super.init(
            defaultsKey: LocalNameFilterPrefixStore.userDefaultsKey,
            resourceName: LocalNameFilterPrefixStore.bundledResourceName,
            noun: "Tiền tố",
            bookStore: .prefixes
        )
    }

    /// Mọi tiền tố của danh sách **Chung**, đúng dạng bộ lọc dùng. Chỗ có ngữ cảnh truyện dùng `allPrefixes(bookId:)`.
    func allPrefixes() -> [LocalNameFilter.Suffix] {
        entries().map(\.suffix)
    }

    /// Danh sách "Tiền tố" hiệu lực của một truyện = Riêng truyện + Chung, bản Riêng thắng cùng chữ cùng loại
    /// (`LocalNameFilter.Configuration.prefixes`, ghép nghĩa, dấu gói tạm). `bookId` rỗng ⇒ chỉ Chung.
    func allPrefixes(bookId: String) -> [LocalNameFilter.Suffix] {
        effective(bookId: bookId)
    }
}
