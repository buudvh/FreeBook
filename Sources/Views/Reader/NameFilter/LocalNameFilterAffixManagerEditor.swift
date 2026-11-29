import SwiftUI

/// Màn **Thêm / Sửa** một tiền tố / hậu tố chọn từ màn **Quản lý tiền tố, hậu tố** (`LocalNameFilterAffixManagerView`).
///
/// Từ 1.3.1176 màn này **không** còn là sheet lớp ba trình bày từ màn Quản lý (anh Bửu: màn Thêm / Sửa mở từ màn Quản lý
/// "hiện rồi tự đóng"): chạm chip / "+ Thêm" ở màn Quản lý ⇒ màn Quản lý đóng, màn này mở **ở lớp hai** từ
/// `LocalNameFilterReviewAffixRows` — cùng lớp với chip ✓ ở hàng Tiền tố / Hậu tố của màn Sửa từ, lối không tự đóng —; đóng
/// màn này (lưu hay vuốt) ⇒ màn Quản lý mở lại. Ghi theo luật phạm vi của lõi rồi báo màn duyệt (`onChanged` ⇒ ghép lại
/// nghĩa + toast), như khi còn nằm trong màn Quản lý.
///
/// - Chạm chip (`request.item != nil`) ⇒ cả name, chữ của mục chọn sẵn (M5b): chọn chữ khác = đổi chữ của mục.
/// - "+ Thêm" ⇒ cả cụm name để thu hẹp bằng ‹ › (M5), R | C chọn sẵn theo nhóm, loại mặc định = nhóm của name.
struct LocalNameFilterAffixManagerEditor: View {
    typealias Editor = LocalNameFilterSuffixEditorSheet
    typealias Flavor = LocalNameFilterAffixListFlavor
    typealias Request = LocalNameFilterAffixManagerView.EditRequest

    let name: String
    let bookId: String
    /// Loại gợi ý cho mục mới = nhóm của name.
    let kind: LocalNameFilter.SuffixKind
    let request: Request
    /// Một thao tác đã ghi: danh sách, khoá, khoá cũ khi đổi chữ, động từ của toast ("Đã thêm" / "Đã lưu").
    let onChanged: (_ flavor: Flavor, _ key: String, _ replaced: String?, _ verb: String) -> Void

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let flavor = request.flavor
        let word = trimmedName
        if let item = request.item {
            Editor(
                flavor: flavor,
                original: item.entry,
                originalScope: item.scope,
                source: flavor.selection(of: item.key, in: word).map { Editor.Source(name: word, selection: $0) },
                bookId: bookId,
                onSave: { saveRequest in save(saveRequest, isNew: saveRequest.original == nil) },
                onRestoreBundled: { restoreBundled(item.entry) }
            )
        } else {
            // "Thêm" mờ cho tới khi phần chọn nằm cuối / đầu name.
            Editor(
                flavor: flavor,
                original: nil,
                initialKind: kind,
                source: Editor.Source(name: word, selection: NSRange(location: 0, length: (word as NSString).length)),
                bookId: bookId,
                initialScope: request.scope,
                onSave: { saveRequest in save(saveRequest, isNew: true) }
            )
        }
    }

    /// `nil` = đã lưu (màn Sửa từ tự đóng); chuỗi = lỗi để màn Sửa từ hiện.
    private func save(_ saveRequest: Editor.SaveRequest, isNew: Bool) -> String? {
        let flavor = request.flavor
        let error = saveRequest.save(in: flavor.store, bookId: bookId)
        if error == nil {
            onChanged(flavor, saveRequest.key, saveRequest.replacedKey, isNew ? "Đã thêm" : "Đã lưu")
        }
        return error
    }

    private func restoreBundled(_ entry: LocalNameFilterSuffixEntry) {
        let flavor = request.flavor
        if let error = flavor.store.restoreBundledValue(key: entry.key) {
            ToastManager.shared.show(message: error, type: .error)
        } else {
            onChanged(flavor, entry.key, nil, "Đã lưu")
        }
    }
}
