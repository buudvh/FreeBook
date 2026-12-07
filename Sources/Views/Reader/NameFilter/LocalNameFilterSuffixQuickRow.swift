import SwiftUI

/// Hàng **"Hậu tố"** hoặc **"Tiền tố"** (`LocalNameFilterAffixListFlavor`) ở màn Sửa từ khi mở từ màn duyệt Lọc name local
/// (plan 2026-11-27-phan-loai-name mục 7 / 10 / L10 / L11, mockup khung 2–3 — anh Bửu: "Ngoài lựa chọn nhanh hãy hiển thị
/// đủ các hậu tố và tiền tố nằm trong cụm", "sắp xếp theo thứ tự số từ tăng dần"). Mọi loại name trừ họ tộc
/// (`LocalNameFilterReviewSuffixContext.affixKind`).
///
/// Đọc danh sách **hiệu lực của truyện** (2026-11-28, mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2):
/// mục Riêng truyện rồi mục Chung không trùng chữ + loại — cùng chữ cùng loại thì bản Riêng thắng
/// (`LocalNameFilterAffixScopedEntry.effective`). Từ 2026-12-07 mỗi Phân loại một danh sách ⇒ mọi thứ của hàng (chip ✓, dấu ●,
/// chip "+") tính theo **danh sách của Phân loại đang chọn**.
///
/// Cuộn ngang, **mọi chip xếp theo số chữ tăng dần** (cùng số chữ ⇒ đứng trước trong name trước):
/// - chip ✓ cho mục hiệu lực **thuộc Phân loại đang chọn** (loại của mục = `kind`, 1.3.1247 — anh Bửu: "Thanh tiền tố hậu tố
///   chỉ được hiển thị tiền tố hậu tố trong danh sách thuộc phân loại đang chọn"; cùng cách lọc với nguồn bóc lõi của cụm nút
///   dịch `phoneticAffixes`) nằm **trong** cụm, dài 1–6 chữ (`Flavor.usablePosition`): hậu tố ở cuối **hoặc giữa**
///   cụm (còn ≥ 1 chữ phía trước), tiền tố ở đầu hoặc giữa cụm (còn ≥ 1 chữ phía sau) — "✓ 长老 · trưởng lão · Nhân danh",
///   chạm ⇒ sửa mục đó ở **đúng phạm vi** của nó (cụm R | C chọn sẵn). Mục đang dùng để ghép nghĩa (hậu tố dài nhất ở
///   **cuối**, tiền tố dài nhất ở **đầu**, đúng loại của name như bộ ghép nghĩa — tính trên danh sách hiệu lực) có dấu ●.
///   Màn sửa mở với **cả name**, chữ của mục chọn sẵn (mockup M5b) — nới / thu bằng ‹ › là đổi chữ của mục;
/// - chip "+ X" cho đoạn cuối (hậu tố) / đầu (tiền tố) 1–3 chữ toàn chữ Hán chưa có trong danh sách hiệu lực **của Phân
///   loại đang chọn** (chữ đã có ở loại khác vẫn gợi ý — mỗi loại một danh sách), chừa ≥ 1 chữ phía bên kia — chạm ⇒ màn
///   thêm với đúng đoạn đó đã chọn (vẫn nới / thu được bằng ‹ ›);
/// - cuối hàng: "+ Thêm" ⇒ màn thêm với **nguyên cụm** name, người dùng thu hẹp bằng ‹ ›.
/// Bản gọn 1.3.1181 (anh Bửu duyệt 2026-12-01): nhãn ngắn "Tiền" / "Hậu" đứng cùng hàng với chip (cột nhãn thẳng hàng "Loại"),
/// không còn dòng nhãn + `?` + ⚙ riêng (dời vào `LocalNameFilterReviewOptionPills`); chip ✓ bỏ tên loại ("✓ 老 · lão"), mục
/// đang ghép nghĩa thay ✓ bằng ● ("● 长老 · trưởng lão") — đủ thông tin vẫn ở nhãn trợ năng.
/// Chip ✓ có badge **R / C** ở góc trên phải như chip nghĩa (mockup N2, `ChipCornerBadge` — R đỏ, C xám), theo mục hiệu lực.
/// Thêm mới (chip "+ X", "+ Thêm …"): màn thêm không có cụm R | C, bấm "Thêm" ⇒ hộp chọn Lưu riêng / Lưu chung (1.3.1188,
/// `LocalNameFilterAffixScopePopup`). Không có thao tác nhấn giữ trên chip — xoá ở màn Quản lý (nút ⚙ ở hàng viên thuốc).
/// Màn thêm / sửa là `LocalNameFilterSuffixEditorSheet` (chế độ thêm từ name hoặc sửa mục có sẵn), ghi theo luật phạm vi của
/// lõi. Lưu được ⇒ `onSaved` (màn duyệt ghép lại nghĩa + toast).
struct LocalNameFilterSuffixQuickRow: View {
    typealias Scoped = LocalNameFilterAffixScopedEntry
    typealias Flavor = LocalNameFilterAffixListFlavor
    typealias Editor = LocalNameFilterSuffixEditorSheet

    let flavor: Flavor
    let name: String
    /// Truyện đang duyệt — danh sách hiệu lực + phạm vi R.
    let bookId: String
    /// Phân loại đang chọn của name (`.person` cho tên người): chỉ hiện chip ✓ của mục loại này + loại gợi ý cho mục mới.
    let kind: LocalNameFilter.SuffixKind
    /// Tăng khi danh sách bị sửa ở chỗ khác (hàng còn lại, màn Quản lý) ⇒ đọc lại.
    let revision: Int
    /// `false` ⇒ name đang tắt "Áp dụng tiền tố, hậu tố" (1.3.1181) — không chip nào mang dấu ● "đang dùng để ghép nghĩa".
    let showsActive: Bool
    /// Mục vừa lưu; `replaced` = khoá cũ khi sửa mục có sẵn mà đổi chữ (街 ⇒ 兰街) — màn duyệt ghép lại cả name mang khoá
    /// cũ; `isNew` = thêm mới (không phải sửa mục có sẵn).
    let onSaved: (_ key: String, _ replaced: String?, _ isNew: Bool) -> Void

    /// Một chip: mục có sẵn (`item != nil`, ✓) hoặc đoạn đầu / cuối gợi ý thêm (`item == nil`, +).
    private struct Chip: Identifiable {
        let key: String
        /// Số chữ (code point).
        let length: Int
        /// Vị trí (code point) của lần xuất hiện dùng được đầu tiên trong name — xếp chip cùng số chữ.
        let position: Int
        let item: Scoped?
        /// Chữ là duy nhất trong danh sách của một loại.
        var id: String { key }
    }

    private struct EditorTarget: Identifiable {
        let id = UUID()
        /// Mục có sẵn để sửa; `nil` = thêm từ name với vùng chọn `selection`.
        let item: Scoped?
        let selection: NSRange
    }

    private static let quickLengths = 1...3

    /// Danh sách hiệu lực + chip đã tính (1.3.1190): chỉ tính lại ở `reload()` (mở, danh sách đổi), **không** ở `init` /
    /// `body` — `init` chạy lại mỗi lượt vẽ màn Sửa từ (lúc mở vẽ nhiều lượt để khớp nấc), mỗi lần đọc + trộn ~1.300 mục rồi
    /// quét chip từng góp phần làm main kẹt 270–410 ms lúc mở (log máy anh Bửu 2026-12-01). `nil` ⇒ lượt vẽ đầu tự tính.
    @State private var snapshot: Snapshot? = nil

    private struct Snapshot {
        /// Chip ✓ + chip "+" theo từng Phân loại — tính sẵn cả bốn vì Phân loại đổi được tại chỗ (không cần đọc lại).
        let chipsByKind: [LocalNameFilter.SuffixKind: [Chip]]
        /// Khoá đang ghép nghĩa (dấu ●) theo từng Phân loại.
        let activeKeys: [LocalNameFilter.SuffixKind: String]
    }

    /// Chỉ dùng khi không có chỗ trình bày của màn Sửa từ (hàng nằm ngoài màn đó).
    @State private var target: EditorTarget? = nil
    /// Gốc màn Sửa từ trình bày màn Thêm / Sửa (1.3.1194) — trình bày từ trong hàng thì iOS 26 dựng lại màn đó, mất
    /// `@State` (AA nháy rồi chữ về cũ, bàn phím tự tắt ở lần chạm đầu).
    @Environment(\.dictEntryChildSheetPresenter) private var childSheetPresenter

    init(
        flavor: Flavor,
        name: String,
        bookId: String,
        kind: LocalNameFilter.SuffixKind,
        revision: Int = 0,
        showsActive: Bool = true,
        onSaved: @escaping (_ key: String, _ replaced: String?, _ isNew: Bool) -> Void
    ) {
        self.flavor = flavor
        self.name = name
        self.bookId = bookId
        self.kind = kind
        self.revision = revision
        self.showsActive = showsActive
        self.onSaved = onSaved
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let scalars = Array(trimmedName.unicodeScalars)
        let current = snapshot ?? makeSnapshot(scalars: scalars)
        // Chỉ danh sách của Phân loại đang chọn (1.3.1247; mỗi loại một danh sách từ 2026-12-07).
        let chips = current.chipsByKind[kind] ?? []
        let activeKey = showsActive ? current.activeKeys[kind] : nil
        HStack(spacing: 6) {
            Text(verbatim: flavor == .prefix ? "Tiền" : "Hậu")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(width: LocalNameFilterReviewCategoryRow.labelWidth, alignment: .leading)
                .accessibilityLabel(flavor.noun)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(chips) { chip in
                        chipButton(chip, isActive: chip.key == activeKey)
                    }
                    Button {
                        open(item: nil, piece: nil)
                    } label: {
                        chipLabel("+ Thêm", highlighted: false)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Thêm \(flavor.lowercasedNoun)")
                }
                // Chừa chỗ cho badge R / C nhô ở góc chip ✓ (ScrollView cắt theo khung của nó) — như thanh chip nghĩa.
                .padding(.top, ChipCornerBadge.inset)
                .padding(.trailing, ChipCornerBadge.inset)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { reload() }
        .onChange(of: revision) { _, _ in reload() }
        .sheet(item: $target) { target in
            editorSheet(for: target)
        }
    }

    private func reload() {
        snapshot = makeSnapshot(scalars: Array(trimmedName.unicodeScalars))
    }

    private func makeSnapshot(scalars: [Unicode.Scalar]) -> Snapshot {
        let entriesByKind = Dictionary(grouping: Scoped.effective(flavor: flavor, bookId: bookId), by: \.entry.kind)
        var chipsByKind: [LocalNameFilter.SuffixKind: [Chip]] = [:]
        var activeKeys: [LocalNameFilter.SuffixKind: String] = [:]
        for kind in LocalNameFilter.SuffixKind.allCases {
            let entries = entriesByKind[kind] ?? []
            chipsByKind[kind] = Self.chips(in: scalars, entries: entries, flavor: flavor)
            activeKeys[kind] = Self.activeKey(in: scalars, entries: entries, flavor: flavor, kind: kind)
        }
        return Snapshot(chipsByKind: chipsByKind, activeKeys: activeKeys)
    }

    // MARK: - Tính chip (theo code point, không theo UTF-16)

    /// Chip ✓ + chip "+" (xem doc của type) của danh sách một loại (`entries` đã lọc theo loại), xếp theo số chữ tăng dần
    /// rồi theo vị trí trong name.
    private static func chips(in scalars: [Unicode.Scalar], entries: [Scoped], flavor: Flavor) -> [Chip] {
        guard scalars.count >= 2 else { return [] }
        var result: [Chip] = []
        var seen = Set<String>()
        for item in entries where !seen.contains(item.key) {
            let key = Array(item.key.unicodeScalars)
            guard let position = flavor.usablePosition(of: key, in: scalars) else { continue }
            seen.insert(item.key)
            result.append(Chip(key: item.key, length: key.count, position: position, item: item))
        }
        for length in quickLengths where length < scalars.count {
            var view = String.UnicodeScalarView()
            view.append(contentsOf: flavor == .suffix ? scalars.suffix(length) : scalars.prefix(length))
            let piece = String(view)
            guard LocalNameFilterSuffixListParser.isHanText(piece), !seen.contains(piece) else { continue }
            seen.insert(piece)
            let position = flavor == .suffix ? scalars.count - length : 0
            result.append(Chip(key: piece, length: length, position: position, item: nil))
        }
        return result.sorted { ($0.length, $0.position) < ($1.length, $1.position) }
    }

    /// Khoá đang dùng để ghép nghĩa (dấu ●) trên danh sách hiệu lực của loại `kind` (`entries` đã lọc theo loại): mục dài
    /// nhất ở **cuối** (hậu tố, còn ≥ 1 chữ phía trước) / **đầu** (tiền tố, còn ≥ 2 chữ phía sau như bộ ghép; tên người còn
    /// ≥ 1 chữ — 1.3.1181, tiền tố Nhân danh ghép cả tên Hán) — bộ ghép chỉ dùng danh sách đúng loại của name
    /// (`LocalNameFilterSetup.meaningSuffix` / `personTitle`, `LocalNameFilterProperNames.prefixed`). Không xét các điều kiện
    /// còn lại của bộ ghép (tên Latin sau tiền tố của name không phải người, danh xưng 1 chữ cần ≥ 3 tên, tách tiền tố / hậu
    /// tố mọi loại của tên Latin, nghĩa cả từ có trong từ điển) — phần thật sự được áp xem gạch chân ở hàng công tắc.
    private static func activeKey(
        in scalars: [Unicode.Scalar],
        entries: [Scoped],
        flavor: Flavor,
        kind: LocalNameFilter.SuffixKind
    ) -> String? {
        let minimumRest = flavor == .suffix || kind == .person ? 1 : 2
        var best: (key: String, length: Int)?
        for item in entries {
            let key = Array(item.key.unicodeScalars)
            guard !key.isEmpty, scalars.count - key.count >= minimumRest else { continue }
            let matches = flavor == .suffix ? scalars.suffix(key.count).elementsEqual(key)
                : scalars.prefix(key.count).elementsEqual(key)
            if matches, key.count > (best?.length ?? 0) { best = (item.key, key.count) }
        }
        return best?.key
    }

    // MARK: - Chip

    @ViewBuilder
    private func chipButton(_ chip: Chip, isActive: Bool) -> some View {
        if let item = chip.item {
            let text = "\(isActive ? "●" : "✓") \(chip.key) · \(item.entry.meaning)"
            let kindText = LocalNameFilterSuffixRow.kindLabel(item.entry.kind)
            let scopeText = item.scope == .book ? "riêng truyện" : "chung"
            Button {
                open(item: item, piece: nil)
            } label: {
                chipLabel(text, highlighted: true)
                    // Badge phạm vi góc trên phải như chip nghĩa (mockup N2): R nền đỏ = riêng truyện, C nền xám = chung —
                    // theo mục hiệu lực (Riêng thắng Chung cùng chữ cùng loại).
                    .overlay(alignment: .topTrailing) {
                        ChipCornerBadge(scope: item.scope == .book ? .book : .global)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                "Sửa \(flavor.lowercasedNoun) \(chip.key), \(item.entry.meaning), \(kindText), \(scopeText)"
                    + (isActive ? ", đang dùng để ghép nghĩa" : "")
            )
        } else {
            Button {
                open(item: nil, piece: chip.key)
            } label: {
                chipLabel("+ \(chip.key)", highlighted: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Thêm \(flavor.lowercasedNoun) \(chip.key)")
        }
    }

    /// Chip kiểu chip lọc của app: mục đã có ⇒ chữ màu nhấn, nền nhấn mờ, viền nhấn; còn lại nền xám mờ.
    private func chipLabel(_ text: String, highlighted: Bool) -> some View {
        Text(verbatim: text)
            .font(.subheadline)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundColor(highlighted ? .accentColor : .primary)
            .background(Capsule().fill(highlighted ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12)))
            .overlay(Capsule().stroke(highlighted ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1))
            .contentShape(Capsule())
    }

    // MARK: - Màn thêm / sửa

    /// `piece == nil` ⇒ nguyên cụm name; đoạn gợi ý nằm cuối (hậu tố) / đầu (tiền tố) name. Vùng chọn tính theo UTF-16 như
    /// màn Sửa từ.
    private func open(item: Scoped?, piece: String?) {
        let total = (trimmedName as NSString).length
        let length = piece.map { ($0 as NSString).length } ?? total
        let location = flavor == .suffix ? total - length : 0
        // Ô nghĩa của màn Sửa từ còn giữ bàn phím thì thả ra trước khi phủ sheet lên (như Kệ 1.3.1173).
        hideKeyboard()
        let action = item.map { "Sửa \($0.key)" } ?? "Thêm \(piece ?? trimmedName)"
        AppLogger.shared.log("🧩 [LọcName] hàng \(flavor.noun) ⇒ " + action)
        let next = EditorTarget(item: item, selection: NSRange(location: location, length: length))
        if let childSheetPresenter {
            childSheetPresenter.present(DictEntryEditChildSheet(name: "\(flavor.noun) · \(action)") {
                editorSheet(for: next)
            })
        } else {
            target = next
        }
    }

    private func editorSheet(for target: EditorTarget) -> some View {
        Group {
            editor(for: target)
        }
        .appGlassSheet()
        // Gạch chân tiền tố / hậu tố của name đang sửa không lan sang màn Thêm / Sửa mục.
        .environment(\.dictEntryAffixUnderline, nil)
        .environment(\.dictEntryPhoneticAffixes, nil)
    }

    @ViewBuilder
    private func editor(for target: EditorTarget) -> some View {
        if let item = target.item {
            // Cả name, chữ của mục chọn sẵn (M5b): chọn chữ khác = đổi chữ của mục (`original` vẫn là mục này).
            Editor(
                flavor: flavor,
                original: item.entry,
                originalScope: item.scope,
                source: flavor.selection(of: item.key, in: trimmedName).map {
                    Editor.Source(name: trimmedName, selection: $0)
                },
                bookId: bookId,
                onSave: { request in save(request, isNew: request.original == nil) },
                onRestoreBundled: { restoreBundled(item.entry) }
            )
        } else {
            Editor(
                flavor: flavor,
                original: nil,
                initialKind: kind,
                source: Editor.Source(name: trimmedName, selection: target.selection),
                bookId: bookId,
                // Nút R | C đang ghim (nhấn giữ ở màn thêm, mockup N3); chưa ghim ⇒ R.
                initialScope: DictEntryEditScopeToggle.defaultIsBookScope ? .book : .common,
                onSave: { request in save(request, isNew: true) }
            )
        }
    }

    /// Ghi theo luật phạm vi của lõi (kiểm lại luật + trùng khoá trên dữ liệu mới nhất). `nil` = đã lưu; chuỗi = lỗi để màn
    /// sửa hiện.
    private func save(_ request: Editor.SaveRequest, isNew: Bool) -> String? {
        let error = request.save(in: flavor.store, bookId: bookId)
        reload()
        if error == nil { onSaved(request.key, request.replacedKey, isNew) }
        return error
    }

    private func restoreBundled(_ entry: LocalNameFilterSuffixEntry) {
        let error = flavor.store.restoreBundledValue(key: entry.key, kind: entry.kind)
        reload()
        if let error {
            ToastManager.shared.show(message: error, type: .error)
        } else {
            onSaved(entry.key, nil, false)
        }
    }
}
