import SwiftUI

/// Khối **hàng phụ** của màn Sửa từ khi mở từ màn duyệt Lọc name local (`DictEntryEditSheet.accessoryRows`). Từ 1.3.1181
/// là **bản gọn** anh Bửu duyệt 2026-12-01 ("thiết kế giao diện sửa từ gọn lại chút"): một khối nền nhạt bốn hàng, nhãn đứng
/// cùng hàng — "Loại" + bốn ô (`LocalNameFilterReviewCategoryRow`), hàng viên thuốc "✓ Tiền tố" · "✓ Hậu tố" (1.3.1187) · "Nới Latin"
/// (chỉ khi truyện bật "Ưu tiên tên Latin") · `?` chung · "đoán" · ⚙ (`LocalNameFilterReviewOptionPills`), "Tiền" và "Hậu"
/// (`LocalNameFilterSuffixQuickRow`). Trước đó mỗi mục có dòng nhãn riêng (mockup
/// https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2 / N6). Mọi name trừ họ tộc.
///
/// Giữ màn **Quản lý tiền tố, hậu tố** (`LocalNameFilterAffixManagerView`) — mở từ đây, không ở màn duyệt: màn duyệt đang
/// trình bày sheet Sửa từ nên không mở thêm sheet được. Từ 1.3.1194 màn Quản lý, màn Thêm / Sửa của nó (và của hai hàng
/// Tiền / Hậu) trình bày qua chỗ trình bày ở **gốc** màn Sửa từ (`DictEntryEditChildSheet`): trình bày từ trong khối này thì
/// iOS 26 dựng lại sheet con mỗi khi focus / bàn phím đổi, mất `@State`. Ngoài màn Sửa từ (không có chỗ trình bày) thì tự
/// `.sheet` như trước. Mỗi lần một hàng / màn quản lý ghi danh sách ⇒ tăng `revision` để cả hai hàng đọc lại (hàng không tự
/// biết hàng kia hay màn quản lý vừa ghi; `onAppear` không chạy lại khi sheet phủ lên đóng) rồi báo màn duyệt
/// (`onAffixChanged` ⇒ ghép lại nghĩa + toast).
///
/// **Thêm / Sửa từ màn Quản lý** (1.3.1176): màn Quản lý không tự mở sheet lớp ba nữa (sheet đó "hiện rồi tự đóng") —
/// chạm chip / "+ Thêm" ⇒ `pendingEdit` + đóng màn Quản lý; `onDismiss` của nó (sau khi đóng xong — không bao giờ trình bày
/// trong cùng lượt với lệnh đóng) mở màn Thêm / Sửa (`LocalNameFilterAffixManagerEditor`) ở lớp hai; đóng màn Thêm / Sửa
/// (lưu hay vuốt) ⇒ mở lại màn Quản lý. Mỗi bước ghi một dòng `🧩 [LọcName]`.
///
/// Nằm trọn trong `accessoryRows` nên nấc vừa khít của màn Sửa từ tự tính cả khối (ghi chú `loc-review-ui-a`): viên thuốc
/// nào hiện quyết định một lần lúc dựng sheet (đồng bộ, không chờ gì), có ngay từ lần đo đầu.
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
    /// Công tắc "Nới đoán tên Latin" của riêng name này (giá trị mở đầu); `nil` = không có viên thuốc (truyện tắt "Ưu tiên
    /// tên Latin", gói cũ chưa có nghĩa máy ghép). Cố định khi sheet mở ⇒ nấc vừa khít đo đúng ngay lần đầu.
    let loosensLatin: Bool?
    /// Nghĩa hiện tại của name do máy đoán ⇒ nhãn "đoán" ở hàng viên thuốc (đổi theo mỗi lần ghép lại).
    let isGuessedMeaning: Bool
    let onLooseChange: (Bool) -> Void
    /// Hai công tắc "Tiền tố" / "Hậu tố" của riêng name này (1.3.1187, giá trị mở đầu; trước là một công tắc chung 1.3.1182);
    /// `nil` = không có viên thuốc (gói cũ chưa có nghĩa máy ghép, name không ghép lại được).
    let affixSwitches: LocalNameFilterDraft.AffixSwitches?
    let onAffixSwitchChange: (Flavor, Bool) -> Void
    /// Một mục vừa thêm / sửa / xoá: danh sách, khoá, khoá cũ khi đổi chữ, động từ của toast.
    let onAffixChanged: (_ flavor: Flavor, _ key: String, _ replaced: String?, _ verb: String) -> Void

    private static let hangScreenName = "Sửa từ · lọc name"

    @State private var revision = 0
    /// Hai công tắc hiện tại (theo viên thuốc) — tắt một viên ⇒ hàng Tiền / Hậu tương ứng bỏ dấu ●.
    @State private var currentSwitches: LocalNameFilterDraft.AffixSwitches? = nil
    @State private var showingManager = false
    /// Yêu cầu thêm / sửa từ màn Quản lý, chờ màn đó đóng xong.
    @State private var pendingEdit: LocalNameFilterAffixManagerView.EditRequest? = nil
    /// Màn Thêm / Sửa đang mở (lớp hai).
    @State private var managerEdit: LocalNameFilterAffixManagerView.EditRequest? = nil
    /// Gốc màn Sửa từ; `nil` ⇒ dùng hai `.sheet` của khối này (`showingManager` / `managerEdit`).
    @Environment(\.dictEntryChildSheetPresenter) private var childSheetPresenter

    var body: some View {
        let switches = currentSwitches ?? affixSwitches ?? LocalNameFilterDraft.AffixSwitches(prefixes: true, suffixes: true)
        VStack(alignment: .leading, spacing: 8) {
            LocalNameFilterReviewCategoryRow(selection: category, original: originalCategory, onSelect: onCategoryChange)
            LocalNameFilterReviewOptionPills(
                switches: affixSwitches,
                loosensLatin: loosensLatin,
                isGuessed: isGuessedMeaning,
                onAffixSwitchChange: { flavor, value in
                    var updated = switches
                    if flavor == .prefix { updated.prefixes = value } else { updated.suffixes = value }
                    currentSwitches = updated
                    onAffixSwitchChange(flavor, value)
                },
                onLooseChange: onLooseChange,
                onManage: { openManager() }
            )
            LocalNameFilterSuffixQuickRow(
                flavor: .prefix, name: name, bookId: bookId, kind: kind, revision: revision,
                showsActive: switches.prefixes,
                onSaved: { key, replaced, isNew in
                    changed(.prefix, key: key, replaced: replaced, verb: isNew ? "Đã thêm" : "Đã lưu")
                }
            )
            LocalNameFilterSuffixQuickRow(
                flavor: .suffix, name: name, bookId: bookId, kind: kind, revision: revision,
                showsActive: switches.suffixes,
                onSaved: { key, replaced, isNew in
                    changed(.suffix, key: key, replaced: replaced, verb: isNew ? "Đã thêm" : "Đã lưu")
                }
            )
        }
        .padding(8)
        // Bối cảnh cho dòng `🐢 [MainHang]` (1.3.1190 — mở màn này từng kẹt main 270–410 ms).
        .onAppear { MainThreadHangMonitor.shared.noteScreen(Self.hangScreenName, visible: true) }
        .onDisappear { MainThreadHangMonitor.shared.noteScreen(Self.hangScreenName, visible: false) }
        // Một khối nền nhạt, tách khỏi phần sửa nghĩa phía trên (bản gọn).
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .sheet(isPresented: $showingManager, onDismiss: managerDidDismiss) {
            managerSheet
        }
        // Gắn trên view khác với sheet Quản lý — hai `.sheet` cùng một view dễ giành nhau lúc chuyển.
        .background(
            Color.clear
                .sheet(item: $managerEdit, onDismiss: editorDidDismiss) { request in
                    editorSheet(for: request)
                }
        )
    }

    private var managerSheet: some View {
        Group {
            LocalNameFilterAffixManagerView(
                name: name, bookId: bookId, kind: kind,
                onChanged: { flavor, key, replaced, verb in changed(flavor, key: key, replaced: replaced, verb: verb) },
                onEdit: { request in requestEdit(request) }
            )
        }
        .appGlassSheet()
    }

    private func editorSheet(for request: LocalNameFilterAffixManagerView.EditRequest) -> some View {
        Group {
            LocalNameFilterAffixManagerEditor(
                name: name, bookId: bookId, kind: kind, request: request,
                onChanged: { flavor, key, replaced, verb in
                    changed(flavor, key: key, replaced: replaced, verb: verb)
                }
            )
        }
        .appGlassSheet()
        .environment(\.dictEntryAffixUnderline, nil)
        .environment(\.dictEntryPhoneticAffixes, nil)
    }

    // MARK: - Quản lý ⇄ Thêm / Sửa

    private func openManager() {
        // Ô nghĩa của màn Sửa từ còn giữ bàn phím thì thả ra trước khi phủ sheet lên.
        hideKeyboard()
        Self.log("mở màn Quản lý (\(name))")
        showManager()
    }

    private func showManager() {
        guard let childSheetPresenter else {
            showingManager = true
            return
        }
        childSheetPresenter.present(DictEntryEditChildSheet(name: "Quản lý tiền tố, hậu tố", onDismiss: managerDidDismiss) {
            managerSheet
        })
    }

    private func requestEdit(_ request: LocalNameFilterAffixManagerView.EditRequest) {
        pendingEdit = request
        Self.log("Quản lý ⇒ \(Self.describe(request)): đóng màn Quản lý, chờ đóng xong")
        if let childSheetPresenter {
            childSheetPresenter.dismiss()
        } else {
            showingManager = false
        }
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
        guard let childSheetPresenter else {
            managerEdit = request
            return
        }
        childSheetPresenter.present(DictEntryEditChildSheet(name: Self.describe(request), onDismiss: editorDidDismiss) {
            editorSheet(for: request)
        })
    }

    private func editorDidDismiss() {
        Self.log("màn Thêm / Sửa đã đóng ⇒ mở lại màn Quản lý")
        showManager()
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
