import SwiftUI

/// Khối **hàng phụ** của màn Sửa từ khi mở từ màn duyệt Lọc name local (`DictEntryEditSheet.accessoryRows`, mockup
/// https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2 / N6): "Phân loại" (`LocalNameFilterReviewCategoryRow`) trên
/// cùng, "Nới đoán tên Latin" (`LocalNameFilterReviewLooseRow`, chỉ khi truyện bật "Ưu tiên tên Latin"), rồi "Tiền tố" (có
/// nút ⚙ cuối dòng nhãn) và "Hậu tố" (`LocalNameFilterSuffixQuickRow`). Mọi name trừ họ tộc.
///
/// Giữ màn **Quản lý tiền tố, hậu tố** (`LocalNameFilterAffixManagerView`) — trình bày ở đây (trong cây view của sheet Sửa
/// từ), không ở màn duyệt: màn duyệt đang trình bày sheet Sửa từ nên không mở thêm sheet được. Mỗi lần một hàng / màn quản
/// lý ghi danh sách ⇒ tăng `revision` để cả hai hàng đọc lại (hàng không tự biết hàng kia hay màn quản lý vừa ghi; `onAppear`
/// không chạy lại khi sheet phủ lên đóng) rồi báo màn duyệt (`onAffixChanged` ⇒ ghép lại nghĩa + toast).
///
/// **Thêm / Sửa từ màn Quản lý** (1.3.1176): màn Quản lý không tự mở sheet lớp ba nữa (sheet đó "hiện rồi tự đóng") —
/// chạm chip / "+ Thêm" ⇒ `pendingEdit` + đóng màn Quản lý; `onDismiss` của nó (sau khi đóng xong — không bao giờ trình bày
/// trong cùng lượt với lệnh đóng) mở màn Thêm / Sửa (`LocalNameFilterAffixManagerEditor`) ở lớp hai, gắn trên một view khác
/// với sheet Quản lý; đóng màn Thêm / Sửa (lưu hay vuốt) ⇒ mở lại màn Quản lý. Mỗi bước ghi một dòng `🧩 [LọcName]`.
///
/// Nằm trọn trong `accessoryRows` nên nấc vừa khít của màn Sửa từ tự tính cả hàng Phân loại và hàng Nới (ghi chú
/// `loc-review-ui-a`): hàng Nới hiện / ẩn quyết định một lần lúc dựng sheet (đồng bộ, không chờ gì), có ngay từ lần đo đầu.
struct LocalNameFilterReviewAffixRows: View {
    typealias Flavor = LocalNameFilterAffixListFlavor

    let name: String
    let bookId: String
    /// Loại gợi ý cho mục mới = nhóm hiện tại của name.
    let kind: LocalNameFilter.SuffixKind
    /// Nhóm đang hiện ở badge.
    let category: LocalNameFilter.Category?
    /// Nhóm lúc lọc nếu lượt duyệt còn nhớ (`LocalNameFilterReviewSuffixContext.originalCategory`).
    let originalCategory: LocalNameFilter.Category?
    let onCategoryChange: (LocalNameFilter.Category) -> Void
    /// Công tắc "Nới đoán tên Latin" của riêng name này (giá trị mở đầu); `nil` = không có hàng (truyện tắt "Ưu tiên tên
    /// Latin", gói cũ chưa có nghĩa máy ghép). Cố định khi sheet mở ⇒ nấc vừa khít đo đúng ngay lần đầu.
    let loosensLatin: Bool?
    /// Nghĩa hiện tại của name do máy đoán ⇒ nhãn "đoán" ở hàng Nới (đổi theo mỗi lần ghép lại).
    let isGuessedMeaning: Bool
    let onLooseChange: (Bool) -> Void
    /// Một mục vừa thêm / sửa / xoá: danh sách, khoá, khoá cũ khi đổi chữ, động từ của toast.
    let onAffixChanged: (_ flavor: Flavor, _ key: String, _ replaced: String?, _ verb: String) -> Void

    @State private var revision = 0
    @State private var showingManager = false
    /// Yêu cầu thêm / sửa từ màn Quản lý, chờ màn đó đóng xong.
    @State private var pendingEdit: LocalNameFilterAffixManagerView.EditRequest? = nil
    /// Màn Thêm / Sửa đang mở (lớp hai).
    @State private var managerEdit: LocalNameFilterAffixManagerView.EditRequest? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            LocalNameFilterReviewCategoryRow(selection: category, original: originalCategory, onSelect: onCategoryChange)
            if let loosensLatin {
                LocalNameFilterReviewLooseRow(isOn: loosensLatin, isGuessed: isGuessedMeaning, onChange: onLooseChange)
            }
            LocalNameFilterSuffixQuickRow(
                flavor: .prefix, name: name, bookId: bookId, kind: kind, revision: revision,
                onManage: { openManager() },
                onSaved: { key, replaced, isNew in
                    changed(.prefix, key: key, replaced: replaced, verb: isNew ? "Đã thêm" : "Đã lưu")
                }
            )
            LocalNameFilterSuffixQuickRow(
                flavor: .suffix, name: name, bookId: bookId, kind: kind, revision: revision,
                onSaved: { key, replaced, isNew in
                    changed(.suffix, key: key, replaced: replaced, verb: isNew ? "Đã thêm" : "Đã lưu")
                }
            )
        }
        .sheet(isPresented: $showingManager, onDismiss: managerDidDismiss) {
            Group {
                LocalNameFilterAffixManagerView(
                    name: name, bookId: bookId, kind: kind,
                    onChanged: { flavor, key, replaced, verb in changed(flavor, key: key, replaced: replaced, verb: verb) },
                    onEdit: { request in requestEdit(request) }
                )
            }
            .appGlassSheet()
        }
        // Gắn trên view khác với sheet Quản lý — hai `.sheet` cùng một view dễ giành nhau lúc chuyển.
        .background(
            Color.clear
                .sheet(item: $managerEdit, onDismiss: editorDidDismiss) { request in
                    Group {
                        LocalNameFilterAffixManagerEditor(
                            name: name, bookId: bookId, kind: kind, request: request,
                            onChanged: { flavor, key, replaced, verb in
                                changed(flavor, key: key, replaced: replaced, verb: verb)
                            }
                        )
                    }
                    .appGlassSheet()
                }
        )
    }

    // MARK: - Quản lý ⇄ Thêm / Sửa

    private func openManager() {
        // Ô nghĩa của màn Sửa từ còn giữ bàn phím thì thả ra trước khi phủ sheet lên.
        hideKeyboard()
        Self.log("mở màn Quản lý (\(name))")
        showingManager = true
    }

    private func requestEdit(_ request: LocalNameFilterAffixManagerView.EditRequest) {
        pendingEdit = request
        Self.log("Quản lý ⇒ \(Self.describe(request)): đóng màn Quản lý, chờ đóng xong")
        showingManager = false
    }

    /// Mọi lần ghi đã tăng `revision` qua `changed()`; ở đây chỉ tăng khi màn Quản lý đóng hẳn — đang chuyển sang màn Thêm /
    /// Sửa thì không, khỏi vẽ lại màn Sửa từ đúng lúc trình bày sheet kế tiếp.
    private func managerDidDismiss() {
        guard let request = pendingEdit else {
            revision += 1
            Self.log("màn Quản lý đã đóng")
            return
        }
        pendingEdit = nil
        Self.log("màn Quản lý đã đóng ⇒ mở \(Self.describe(request))")
        managerEdit = request
    }

    private func editorDidDismiss() {
        Self.log("màn Thêm / Sửa đã đóng ⇒ mở lại màn Quản lý")
        showingManager = true
    }

    private static func describe(_ request: LocalNameFilterAffixManagerView.EditRequest) -> String {
        let scope = request.scope == .book ? "R" : "C"
        if let item = request.item { return "Sửa \(request.flavor.lowercasedNoun) \(item.key) (\(scope))" }
        return "Thêm \(request.flavor.lowercasedNoun) (\(scope))"
    }

    private static func log(_ message: String) {
        AppLogger.shared.log("🧩 [LọcName] " + message)
    }

    private func changed(_ flavor: Flavor, key: String, replaced: String?, verb: String) {
        revision += 1
        onAffixChanged(flavor, key, replaced, verb)
    }
}
