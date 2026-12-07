import SwiftUI

/// Màn **Quản lý tiền tố, hậu tố** của một name (2026-11-28, mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung
/// M3 / M4 / M5 / M5b, plan mục C9) — mở từ nút tròn ⚙ cuối dòng "Tiền tố" ở màn Sửa từ của màn duyệt Lọc name local.
///
/// Kiểu thẻ chip như màn Quản lý nghĩa từ (`ManageDefinitionsView`): đầu màn là name + âm Hán-Việt, một thẻ bốn nhóm
/// Tiền tố · Riêng truyện / Tiền tố · Chung / Hậu tố · Riêng truyện / Hậu tố · Chung (`LocalNameFilterAffixManagerGroupView`).
/// **Chỉ mục nằm trong name** — cùng luật chip ✓ (`LocalNameFilterAffixListFlavor.usablePosition`: tiền tố ở đầu / giữa,
/// hậu tố ở cuối / giữa, 1–6 chữ), xếp theo số chữ tăng dần rồi vị trí; nhóm Chung giữ cả mục đang bị bản Riêng cùng chữ
/// cùng loại che (chip mờ, ghi "bị che"). Mỗi Phân loại một danh sách (2026-12-07) ⇒ cùng chữ ở hai loại là hai chip.
///
/// Mỗi thao tác **lưu ngay** rồi báo màn duyệt (`onChanged` ⇒ ghép lại nghĩa các name + toast "Đã … hậu tố X · ghép lại N
/// name"), không chờ đóng màn như Quản lý nghĩa từ:
/// - chạm chip ⇒ màn **Sửa từ** của mục đó với cả name, chữ của mục chọn sẵn để nới / thu bằng ‹ › (đổi chữ của mục),
///   R | C đúng phạm vi (`LocalNameFilterSuffixEditorSheet` có `original` + `source` — M5b);
/// - ⓧ ⇒ hộp hỏi lại (M4: "Xoá hậu tố 语?", dòng phụ nói phạm vi) rồi xoá;
/// - "+ Thêm" ⇒ màn **Thêm từ** với cả cụm name để thu hẹp bằng ‹ ›, R | C chọn sẵn theo nhóm, loại mặc định = nhóm của name
///   (M5).
///
/// **Màn Thêm / Sửa phủ lên, màn này đứng yên** (1.3.1203, anh Bửu: "Hãy làm nó đứng nguyên đó, chỉ là bị che bởi sheet mới
/// như sửa từ ấy, chứ đừng đóng lại, tắt sheet con thì mở lên khó chịu lắm"): chạm chip / "+ Thêm" ⇒ màn Thêm / Sửa
/// (`LocalNameFilterAffixManagerEditor`) là **sheet đo trước** gắn ở gốc màn này (`.glassPremeasuredSheet` — UIKit trình bày
/// chồng lên, `UIHostingController` riêng nên không dính lỗi dựng lại sheet lồng của iOS 26); đóng nó (lưu hay vuốt) ⇒ màn
/// này vẫn ở đó, đọc lại danh sách. 1.3.1176–1202 từng làm ngược lại (đóng màn này ⇒ mở màn Thêm / Sửa ở lớp hai ⇒ đóng nó thì
/// mở lại màn này, chạy lên lại mỗi lần) để tránh sheet **lớp ba** SwiftUI "hiện rồi tự đóng" — lỗi đó là của `.sheet` lồng,
/// sheet đo trước không bị.
struct LocalNameFilterAffixManagerView: View {
    typealias Flavor = LocalNameFilterAffixListFlavor
    typealias Scope = LocalNameFilterAffixListStore.Scope
    typealias Scoped = LocalNameFilterAffixScopedEntry

    /// Một nhóm của thẻ: danh sách + phạm vi.
    private struct GroupKey: Hashable {
        let flavor: Flavor
        let scope: Scope
    }

    /// Một yêu cầu thêm / sửa (màn Thêm / Sửa phủ lên).
    struct EditRequest: Identifiable {
        let id = UUID()
        let flavor: Flavor
        /// Mục để sửa; `nil` = thêm vào nhóm `scope`.
        let item: Scoped?
        let scope: Scope

        /// "Sửa hậu tố 语 (R)" / "Thêm tiền tố (C)" — cho log `🧩 [LọcName]`.
        var logDescription: String {
            let scopeLabel = scope == .book ? "R" : "C"
            if let item { return "Sửa \(flavor.lowercasedNoun) \(item.key) (\(scopeLabel))" }
            return "Thêm \(flavor.lowercasedNoun) (\(scopeLabel))"
        }
    }

    /// Thứ tự nhóm như mockup: tiền tố trên, hậu tố dưới; Riêng trước Chung.
    private static let groupOrder: [GroupKey] = [
        GroupKey(flavor: .prefix, scope: .book), GroupKey(flavor: .prefix, scope: .common),
        GroupKey(flavor: .suffix, scope: .book), GroupKey(flavor: .suffix, scope: .common)
    ]

    let name: String
    let bookId: String
    /// Loại gợi ý cho mục mới = nhóm của name.
    let kind: LocalNameFilter.SuffixKind
    /// Một thao tác đã ghi (xoá ở đây, thêm / sửa ở màn Thêm / Sửa phủ lên): danh sách, khoá, khoá cũ khi đổi chữ, động từ
    /// của toast.
    let onChanged: (_ flavor: Flavor, _ key: String, _ replaced: String?, _ verb: String) -> Void

    @State private var groups: [GroupKey: [Scoped]]
    @State private var deleteTarget: Scoped? = nil
    /// Danh sách của mục đang chờ hỏi xoá.
    @State private var deleteFlavor: Flavor = .suffix
    /// Màn Thêm / Sửa đang phủ lên màn này.
    @State private var editing: EditRequest? = nil

    /// Tính một lần lúc mở: `body` chạy lại mỗi lần đọc lại danh sách, không tra `phienAmMap` ở đó.
    private let hanViet: String

    init(
        name: String,
        bookId: String,
        kind: LocalNameFilter.SuffixKind,
        onChanged: @escaping (_ flavor: Flavor, _ key: String, _ replaced: String?, _ verb: String) -> Void
    ) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = trimmed
        self.bookId = bookId
        self.kind = kind
        self.onChanged = onChanged
        self.hanViet = LocalNameFilterAffixListStore.suggestedMeaning(for: trimmed)
        _groups = State(initialValue: Self.loadGroups(name: trimmed, bookId: bookId))
    }

    /// Sheet đo trước (1.3.1200, mở qua chỗ trình bày ở gốc màn Sửa từ — `DictEntryEditChildSheet`): `VStack` có chiều cao
    /// tự nhiên, không `NavigationStack`. 1.3.1195 cho cao vừa nội dung bằng `.fittedSheet` (anh Bửu: "cao quá, dư một mảng
    /// lớn ở dưới"); đường `.sheet` cũ (không có chỗ trình bày) vẫn dùng cách đó.
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            GlassSheetTitleBar("Tiền tố · Hậu tố")
            wordHeader
            groupsCard
            statusLine
        }
        .glassSheetContentPadding()
        .premeasuredFallbackFitted("Quản lý tiền tố, hậu tố")
        .onAppear { reload() }
        // Thêm / Sửa phủ lên màn này, màn này đứng yên (xem doc của type).
        .glassPremeasuredSheet(
            item: $editing, key: "Thêm / Sửa tiền tố, hậu tố (Quản lý)", onDismiss: editorDidDismiss
        ) { request in
            LocalNameFilterAffixManagerEditor(name: name, bookId: bookId, kind: kind, request: request, onChanged: onChanged)
                // Gạch chân / phiên âm tiền tố, hậu tố của name đang sửa không lan sang màn Thêm / Sửa mục.
                .environment(\.dictEntryAffixUnderline, nil)
                .environment(\.dictEntryPhoneticAffixes, nil)
        }
        .alert(
            deleteTitle,
            isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }),
            presenting: deleteTarget
        ) { item in
            Button("Huỷ", role: .cancel) { deleteTarget = nil }
            Button("Xoá", role: .destructive) { delete(item, flavor: deleteFlavor) }
        } message: { item in
            Text(verbatim: deleteMessage(for: item, flavor: deleteFlavor))
        }
    }

    // MARK: - Bố cục

    private var wordHeader: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: name)
                .font(.title2)
                .fontWeight(.bold)
                .lineLimit(2)
            Text(verbatim: hanViet)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), phiên âm \(hanViet)")
    }

    private var groupsCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(Self.groupOrder.enumerated()), id: \.element) { index, key in
                if index > 0 {
                    Divider()
                        .padding(.leading, 14)
                }
                LocalNameFilterAffixManagerGroupView(
                    flavor: key.flavor,
                    scope: key.scope,
                    items: groups[key] ?? [],
                    shadowedItems: shadowedItems(for: key.flavor),
                    onTap: { item in
                        edit(EditRequest(flavor: key.flavor, item: item, scope: item.scope))
                    },
                    onDelete: { item in
                        deleteFlavor = key.flavor
                        deleteTarget = item
                    },
                    onAdd: {
                        edit(EditRequest(flavor: key.flavor, item: nil, scope: key.scope))
                    }
                )
            }
        }
        .background(AppGlassSheetModifier.rowFill, in: RoundedRectangle(cornerRadius: 14))
    }

    /// "Bản Riêng truyện thắng bản Chung cùng chữ cùng loại (ở đây: 语)." + lời nhắc lưu ngay (mockup M3).
    private var statusLine: some View {
        var shadowed: [String] = []
        for flavor in [Flavor.prefix, .suffix] {
            let hidden = shadowedItems(for: flavor)
            let commonItems = groups[GroupKey(flavor: flavor, scope: .common)] ?? []
            shadowed.append(contentsOf: commonItems.filter { hidden.contains($0.entry.itemKey) }.map(\.key))
        }
        let example = shadowed.isEmpty ? "" : " (ở đây: \(shadowed.joined(separator: ", ")))"
        return Text(verbatim: "Bản Riêng truyện thắng bản Chung cùng chữ cùng loại\(example).\n"
            + "Mỗi thao tác lưu ngay, rồi ghép lại nghĩa các name trong màn duyệt.")
            .font(.footnote)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, alignment: .center)
    }

    // MARK: - Đọc danh sách

    private static func loadGroups(name: String, bookId: String) -> [GroupKey: [Scoped]] {
        let scalars = Array(name.unicodeScalars)
        var result: [GroupKey: [Scoped]] = [:]
        for flavor in [Flavor.prefix, .suffix] {
            result[GroupKey(flavor: flavor, scope: .book)] =
                inName(Scoped.book(flavor: flavor, bookId: bookId), scalars: scalars, flavor: flavor)
            result[GroupKey(flavor: flavor, scope: .common)] =
                inName(Scoped.common(flavor: flavor), scalars: scalars, flavor: flavor)
        }
        return result
    }

    /// Mục nằm trong name (luật chip ✓), xếp theo số chữ tăng dần rồi vị trí trong name.
    private static func inName(_ items: [Scoped], scalars: [Unicode.Scalar], flavor: Flavor) -> [Scoped] {
        guard scalars.count >= 2 else { return [] }
        let placed: [(item: Scoped, length: Int, position: Int)] = items.compactMap { item in
            let key = Array(item.key.unicodeScalars)
            guard let position = flavor.usablePosition(of: key, in: scalars) else { return nil }
            return (item, key.count, position)
        }
        return placed.sorted { ($0.length, $0.position) < ($1.length, $1.position) }.map(\.item)
    }

    private func reload() {
        groups = Self.loadGroups(name: name, bookId: bookId)
    }

    // MARK: - Thêm / Sửa (phủ lên)

    private func edit(_ request: EditRequest) {
        AppLogger.shared.log("🧩 [LọcName] Quản lý ⇒ \(request.logDescription): phủ lên, màn Quản lý đứng yên")
        editing = request
    }

    /// Lưu hay vuốt đóng: mọi lần ghi đã báo màn duyệt qua `onChanged`; ở đây chỉ đọc lại danh sách của màn này.
    private func editorDidDismiss() {
        AppLogger.shared.log("🧩 [LọcName] màn Thêm / Sửa đã đóng ⇒ màn Quản lý đọc lại danh sách")
        reload()
    }

    /// Chữ + loại có bản Riêng trong name ⇒ bản Chung cùng chữ cùng loại đang bị che.
    private func shadowedItems(for flavor: Flavor) -> Set<LocalNameFilterSuffixEntry.ItemKey> {
        Set((groups[GroupKey(flavor: flavor, scope: .book)] ?? []).map(\.entry.itemKey))
    }

    // MARK: - Xoá (M4)

    private var deleteTitle: String {
        "Xoá \(deleteFlavor.lowercasedNoun) \(deleteTarget?.key ?? "")?"
    }

    /// Dòng phụ nói rõ phạm vi: Chung ⇒ mọi truyện; Riêng ⇒ chỉ truyện này (còn bản chung cùng chữ thì nói sẽ dùng lại).
    private func deleteMessage(for item: Scoped, flavor: Flavor) -> String {
        let regroup = "Name đang ghép bằng \(item.key) sẽ ghép lại nghĩa."
        let kindLabel = LocalNameFilterSuffixRow.kindLabel(item.entry.kind)
        switch item.scope {
        case .common:
            return "\(flavor.noun) chung · \(kindLabel) — xoá khỏi danh sách của mọi truyện. \(regroup)"
        case .book:
            let hasCommon = flavor.store.existingEntry(key: item.key, kind: item.entry.kind) != nil
            let fallback = hasCommon ? " Truyện này dùng lại bản chung \(item.key)." : ""
            return "\(flavor.noun) riêng · \(kindLabel) — chỉ xoá khỏi truyện này.\(fallback) \(regroup)"
        }
    }

    private func delete(_ item: Scoped, flavor: Flavor) {
        deleteTarget = nil
        let error = flavor.store.delete(key: item.key, kind: item.entry.kind, scope: item.scope, bookId: bookId)
        reload()
        if let error {
            ToastManager.shared.show(message: error, type: .error)
        } else {
            onChanged(flavor, item.key, nil, "Đã xoá")
        }
    }
}
