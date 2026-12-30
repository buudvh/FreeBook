import SwiftUI

/// Bảng duyệt danh sách tên riêng trích xuất từ văn bản truyện.
///
/// Từ 1.3.469 card **không** còn nút Lưu: nút Lưu là `Menu` 2 mục trên thanh điều hướng của
/// `ReaderAINameReviewSheet` (đúng khuôn `AddWordSheet`). Card chỉ còn hiển thị danh sách, ô tìm, sắp xếp,
/// chọn/bỏ chọn, sửa và xoá từng mục. Sắp xếp ở `+Sorting`, ô tìm + phần đang hiện ở `+Filtering`, so nghĩa + menu
/// "Chọn ⌄" ở `+MeaningCompare`.
///
/// Hàng theo khuôn hàng VP/Name (`DictionaryEntryRow`, 1.3.1060): dòng 2 là **chữ** nghĩa (không còn ô nhập), không
/// còn nút bút chì — chạm khối chữ (tên + badge + nghĩa) ⇒ nơi dùng mở màn Sửa từ. Ô vuông chọn và ✕ là nút riêng
/// nên chạm chúng không mở màn sửa; card nằm trong `ScrollView` + `LazyVStack` (không phải `List`) nên `.plain` đủ.
///
/// Khối đầu **dính** (plan `2026-11-27-phan-loai-name` mục L14, anh Bửu: "các chip và search hiển thị kiểu sticky để
/// scroll xuống vẫn thấy"): cả thẻ là **một** `LazyVStack(pinnedViews: [.sectionHeaders])` với một `Section` — đầu thẻ
/// (số name, "?", sắp xếp, menu "Chọn ⌄") + ô tìm + hàng chip loại (chỉ luồng lọc local) là tiêu đề section, cuộn xuống vẫn
/// nằm trên cùng vùng cuộn của sheet. Thẻ phải là con trực tiếp của `ScrollView` (`ReaderAINameReviewSheet`) — bọc thêm
/// `VStack` / `List` là mất ghim. Tiêu đề tô nền đặc bằng nền thẻ (`cardBackground`, gồm cả dải đệm 12 pt phía trên) để
/// hàng cuộn qua bên dưới không lộ chữ. Không đổ bóng lúc dính (đo vị trí cần `onGeometryChange` — iOS 18).
public struct ReaderAINameReviewCardView: View {
    @Binding public var names: [AIExtractedName]
    public var onDelete: ((UUID) -> Void)? = nil
    /// Chạm thân hàng của một mục: nơi dùng mở màn Sửa từ (card không biết truyện nên không tự mở). `nil` ⇒ chạm
    /// không làm gì.
    public var onEdit: ((UUID) -> Void)? = nil
    /// Thùng rác › "Không phải name" (luồng "Lọc name local"): nơi dùng thêm mục vào danh sách loại bỏ **theo phạm vi**
    /// (riêng truyện / mọi truyện, 2026-11-28 mockup N1), trả `true` khi đã thêm. Có ⇒ thùng rác mở menu "Bỏ khỏi lần này"
    /// / "Không phải name · riêng truyện" / "Không phải name · mọi truyện". Từ 1.3.1181 (anh Bửu: "sửa thành gạch bỏ và hoàn
    /// tác như bên AI") cả ba **gạch** hàng (`AIExtractedName.localStrike`) thay cho bỏ khỏi danh sách; hàng gạch hiện ↶ Hoàn
    /// tác (`restoreLocal`). Luồng AI dùng `onToggleStrike` (gạch / bỏ gạch); không truyền cả hai ⇒ thùng rác xoá khỏi danh
    /// sách đang duyệt.
    public var onBlock: ((UUID, LocalNameFilter.BlockScope) -> Bool)? = nil
    /// ↶ Hoàn tác của hàng gạch vì "Không phải name" (luồng "Lọc name local"): nơi dùng gỡ cụm khỏi danh sách của phạm vi,
    /// trả `true` khi đã gỡ (hoặc cụm không còn trong đó) ⇒ card bỏ gạch.
    public var onUnblock: ((UUID, LocalNameFilter.BlockScope) -> Bool)? = nil
    /// Luồng "Lọc name local": gạch chân phần tiền tố / hậu tố đang áp ở chữ Hán và nghĩa (1.3.1181,
    /// `LocalNameFilterAffixHighlight`). `nil` = chữ trơn.
    var affixHighlight: LocalNameFilterAffixHighlight? = nil
    /// Luồng AI (anh Bửu 2026-11-27): có ⇒ thùng rác **gạch** hàng thay cho xoá; hàng gạch hiện ↶ Hoàn tác (bấm = bỏ gạch).
    /// Trạng thái gạch do nơi dùng giữ (`struckKeys`, khoá = vế trái đã trim) và lưu vào tin nguồn.
    public var onToggleStrike: ((UUID) -> Void)? = nil
    /// Khoá đang gạch — hàng gạch ngang + mờ, ô chọn khoá, không mở màn sửa, menu "Chọn ⌄" bỏ qua.
    public var struckKeys: Set<String> = []
    /// Luồng "Lọc name local" (mockup LAC khung 3): hàng chip lọc theo loại (`ReaderAINameReviewCategoryBar`) + badge loại
    /// có màu. Chip (cùng ô tìm) **chỉ ẩn hàng**: menu "Chọn ⌄" áp lên mục đang hiện, còn số ở tiêu đề và nút Lưu
    /// của sheet vẫn tính trên cả `names`, kể cả mục đang bị ẩn (`+Filtering`). Luồng AI: `false` (không chip, badge xám).
    public var showsCategoryFilter: Bool = false
    /// "Name từ tiện ích" (mockup N4): hàng chip Tất cả · Giữ · Bị loại · từng lý do (`NameSourceReviewChipBar`) — chỉ ẩn hàng.
    var showsAutoFilterBar: Bool = false

    // `internal` (không `private`): `+Sorting` / `+Filtering` dùng chung.
    /// Chip lọc kiểu web đang chọn (`nil` = Tất cả); chỉ dùng khi `showsAutoFilterBar`.
    @State var autoFilterChip: NameSourceReviewChipBar.Chip?
    @State var sortMode: SortMode
    /// Nhóm chip đang chọn (`nil` = Tất cả); chỉ dùng khi `showsCategoryFilter`.
    @State var categoryFilter: LocalNameFilter.Category?
    /// Chữ trong ô tìm (`+Filtering`) — cả hai luồng.
    @State var searchText: String = ""
    /// Kiểu sắp lúc mở card — quyết định menu có các kiểu theo số lần không.
    let initialSortMode: SortMode

    public init(
        names: Binding<[AIExtractedName]>,
        onDelete: ((UUID) -> Void)? = nil,
        onEdit: ((UUID) -> Void)? = nil,
        initialSortMode: SortMode = .newThenDifferentFirst,
        onBlock: ((UUID, LocalNameFilter.BlockScope) -> Bool)? = nil,
        struckKeys: Set<String> = [],
        onToggleStrike: ((UUID) -> Void)? = nil,
        showsCategoryFilter: Bool = false,
        onUnblock: ((UUID, LocalNameFilter.BlockScope) -> Bool)? = nil
    ) {
        self._names = names
        self.onDelete = onDelete
        self.onEdit = onEdit
        self.initialSortMode = initialSortMode
        self._sortMode = State(initialValue: initialSortMode)
        self.onBlock = onBlock
        self.struckKeys = struckKeys
        self.onToggleStrike = onToggleStrike
        self.showsCategoryFilter = showsCategoryFilter
        self.onUnblock = onUnblock
    }

    /// Hàng gạch: luồng lọc local theo `localStrike` của mục, luồng AI theo khoá của tin nguồn.
    func isStruck(_ item: AIExtractedName) -> Bool {
        item.localStrike != nil
            || (onToggleStrike != nil && struckKeys.contains(item.original.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private var struckCount: Int {
        names.filter { isStruck($0) }.count
    }

    /// Nhóm lọc có hiệu lực: nhóm đã chọn không còn mục nào (bỏ / chặn hết) ⇒ về Tất cả. Xét trên **cả** `names`, không
    /// theo ô tìm.
    var activeCategoryFilter: LocalNameFilter.Category? {
        guard showsCategoryFilter, let categoryFilter,
              names.contains(where: { LocalNameFilterCategoryBadge.category(forLabel: $0.category) == categoryFilter })
        else { return nil }
        return categoryFilter
    }

    /// Nền thẻ — cũng là nền đặc của khối đầu dính (`stickyHeader`), để hai lớp liền một màu.
    static var cardBackground: Color { Color(UIColor.secondarySystemBackground) }

    public var body: some View {
        let activeFilter = activeCategoryFilter
        // Một tập cho cả ba chỗ: hàng nào hiện, dòng "Không có name khớp", menu "Chọn ⌄".
        let visible = visibleNameIDs(activeFilter: activeFilter)
        // Danh sách tên riêng. `LazyVStack`: mỗi lần chọn/bỏ chọn (hay sửa nghĩa) `names` đổi, `VStack` thường
        // cập nhật lại MỌI hàng — vài trăm tên là giật; lazy chỉ dựng hàng đang hiện. `pinnedViews` ghim khối đầu (L14).
        LazyVStack(alignment: .leading, spacing: 6, pinnedViews: [.sectionHeaders]) {
            Section {
                if let visible, visible.isEmpty {
                    noMatchRow
                }

                ForEach($names) { $item in
                    // Ô tìm / chip loại chỉ ẩn hàng; vẫn duyệt cả `$names` (không lọc mảng binding: xoá mục lúc đang lọc
                    // là binding lệch chỉ số).
                    if visible?.contains(item.id) ?? true {
                        HStack(spacing: 4) {
                            // Vùng chạm 44×44 (mức tối thiểu của Apple) thay cho icon 16 pt trơn.
                            Button(action: {
                                item.isSelected.toggle()
                            }) {
                                Image(systemName: item.isSelected ? "checkmark.square.fill" : "square")
                                    .foregroundColor(item.isSelected ? Color(red: 90/255.0, green: 170/255.0, blue: 255/255.0) : .secondary)
                                    .font(.system(size: 22))
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            // Hàng gạch không chọn được ⇒ không bao giờ được lưu.
                            .disabled(isStruck(item))
                            .opacity(isStruck(item) ? 0.35 : 1)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    // Cỡ chữ theo hàng VP/Name (`DictionaryEntryRow`): tên `.headline`, nghĩa `.subheadline`.
                                    keyText(item)
                                        .font(.headline)
                                        .foregroundColor(.primary)
                                        .strikethrough(isStruck(item))
                                        // Một hàng, giành chỗ trước nhãn lý do; dài quá thì thu nhỏ, không xuống hàng.
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                        .layoutPriority(1)

                                    ReaderAINameReviewBadges(item: item, colorsCategory: showsCategoryFilter)
                                    if let reason = item.localStrike { strikeReasonLabel(reason, autoReason: item.autoFilterReason) }
                                }

                                // Hàng khác nghĩa: "<nghĩa mới> · đang: <nghĩa đang dùng>" cùng một dòng (`+MeaningCompare`).
                                (meaningText(item) + appliedMeaningSuffix(item))
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                    .strikethrough(isStruck(item))
                                    .lineLimit(1)
                            }
                            .opacity(isStruck(item) ? 0.45 : 1)
                            // Thân hàng (chữ + khoảng trống tới ✕) mở màn Sửa từ — như `DictionaryEntryRow`, không bọc cả
                            // hàng trong `Button`. Chọn/bỏ chọn chỉ còn ở ô vuông bên trái.
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.trailing, 4)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                // Hàng gạch: bỏ gạch trước rồi mới sửa được.
                                guard !isStruck(item) else { return }
                                onEdit?(item.id)
                            }

                            // Nút xóa từng mục; luồng lọc local (`onBlock`) ⇒ menu ba lựa chọn.
                            removeControl(item: item, struck: isStruck(item))
                        }
                        // Không đệm hai bên: khung 44 pt của ô chọn (trái) và ✕ (phải) đã tự chừa lề, hai icon cách mép đều nhau.
                        .padding(.vertical, 4)
                        .background(Color(UIColor.tertiarySystemBackground))
                        .cornerRadius(8)
                        .accessibilityAction(named: "Sửa") {
                            guard !isStruck(item) else { return }
                            onEdit?(item.id)
                        }
                    }
                }
            } header: {
                stickyHeader(visible: visible, activeFilter: activeFilter)
            }
        }
        // Lề trên của thẻ nằm trong khối đầu (`stickyHeader`) để lúc dính dải đệm phía trên cũng có nền đặc.
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .background(Self.cardBackground)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .onAppear {
            applySorting()
        }
    }

    /// Khối đầu dính (L14): đầu thẻ + ô tìm + hàng chip loại (chỉ luồng lọc local; luồng AI chỉ đầu thẻ + ô tìm). Nền đặc
    /// tô **sau** đệm nên phủ cả dải 12 pt phía trên lẫn khoảng dưới hàng chip — hàng cuộn qua không lộ chữ.
    private func stickyHeader(visible: Set<UUID>?, activeFilter: LocalNameFilter.Category?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "tag.fill")
                        .foregroundColor(Color(red: 90/255.0, green: 170/255.0, blue: 255/255.0))
                    Text("Tên riêng (\(names.count))")
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if struckCount > 0 {
                        Text("· đã gạch \(struckCount)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    meaningCompareHelp
                }
                Spacer()

                sortMenu

                selectionMenu(visible: visible)
            }
            .padding(.bottom, 2)

            // Ô tìm trên hàng chip (mockup khung 2); luồng AI không có chip nên nằm ngay dưới đầu thẻ.
            searchField

            if showsCategoryFilter {
                ReaderAINameReviewCategoryBar(names: names, active: activeFilter) { categoryFilter = $0 }
            }
            if showsAutoFilterBar {
                NameSourceReviewChipBar(names: names, active: activeAutoFilterChip) { autoFilterChip = $0 }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 12)
        // Cộng `spacing` 6 của stack ⇒ cách hàng đầu ~10 pt như khi khối đầu còn là con của `VStack(spacing: 10)`.
        .padding(.bottom, 4)
        .background(Self.cardBackground)
    }

    /// Nút xoá (thùng rác) của một hàng. Hàng đang gạch (cả hai luồng) ⇒ ↶ Hoàn tác xanh. Luồng AI (`onToggleStrike`): gạch.
    /// Luồng lọc local (`onBlock`, mockup N1): menu "Bỏ khỏi lần này" / "Không phải name · riêng truyện" / "Không phải name ·
    /// mọi truyện" (chữ đỏ) — cả ba gạch hàng (1.3.1181), hai mục sau còn thêm cụm vào danh sách qua `onBlock`. Không có cả
    /// hai ⇒ xoá ngay như cũ.
    @ViewBuilder
    private func removeControl(item: AIExtractedName, struck: Bool) -> some View {
        let id = item.id
        let term = item.original
        if struck {
            Button(action: {
                if item.localStrike != nil { restoreLocal(id: id) } else { onToggleStrike?(id) }
            }) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.green)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hoàn tác gạch \(term)")
        } else if let onToggleStrike {
            // Luồng AI: gạch / bỏ gạch, không xoá (anh Bửu 2026-11-27 — xoá nhầm là mất dòng trong tin AI).
            Button(action: { onToggleStrike(id) }) { removeIcon }
                .buttonStyle(.plain)
                .accessibilityLabel("Gạch \(term)")
        } else if onBlock != nil {
            Menu {
                Button {
                    strikeLocal(id: id, reason: .skipped)
                } label: {
                    Label("Bỏ khỏi lần này", systemImage: "minus.circle")
                }
                Button {
                    blockItem(id: id, scope: .book)
                } label: {
                    Label("Không phải name · riêng truyện", systemImage: "nosign")
                }
                Button(role: .destructive) {
                    blockItem(id: id, scope: .common)
                } label: {
                    Label("Không phải name · mọi truyện", systemImage: "nosign")
                }
            } label: {
                removeIcon
            }
            .accessibilityLabel("Bỏ \(term)")
        } else {
            Button(action: {
                deleteItem(id: id)
            }) {
                removeIcon
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Bỏ \(term)")
        }
    }

    /// Nút xoá **giống hàng danh sách từ điển** (`DictionaryEntryRow`: `trash` đỏ `.subheadline` — anh Bửu: "đổi thành
    /// nút xóa giống danh sách trong từ điển"), vùng chạm 44 × 44 bằng ô vuông chọn bên trái (anh chê ✕ cũ nhỏ khó bấm).
    private var removeIcon: some View {
        Image(systemName: "trash")
            .font(.subheadline)
            .foregroundColor(.red)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    /// Báo nơi dùng **trước** khi xoá: nơi dùng cần tra mục theo `id` (vd lấy khoá để xoá hẳn khỏi tin nguồn).
    private func deleteItem(id: UUID) {
        onDelete?(id)
        names.removeAll(where: { $0.id == id })
    }

    /// "Không phải name" (theo phạm vi): nơi dùng thêm cụm vào danh sách (còn tra được mục theo `id`); thêm được ⇒ gạch hàng
    /// với lý do theo phạm vi (thêm lỗi ⇒ nơi dùng đã toast, hàng giữ nguyên).
    private func blockItem(id: UUID, scope: LocalNameFilter.BlockScope) {
        guard onBlock?(id, scope) == true else { return }
        strikeLocal(id: id, reason: scope == .book ? .blockedBook : .blockedCommon)
    }

    /// Gạch một hàng của luồng lọc local + bỏ chọn (hàng gạch không lưu / xuất). Ghi `names` một lần.
    private func strikeLocal(id: UUID, reason: AIExtractedName.LocalStrike) {
        guard let index = names.firstIndex(where: { $0.id == id }) else { return }
        var updated = names
        updated[index].localStrike = reason
        updated[index].isSelected = false
        names = updated
    }

    /// ↶ Hoàn tác của hàng gạch luồng lọc local: "Không phải name" ⇒ nơi dùng gỡ cụm khỏi danh sách trước (gỡ lỗi ⇒ giữ
    /// gạch). Bỏ gạch ⇒ tích lại theo luật tích lúc vào màn duyệt (1.3.1142; từ 1.3.1241 từ mới + khác nghĩa —
    /// `AIExtractedName.isPreselectedForReview`).
    private func restoreLocal(id: UUID) {
        guard let index = names.firstIndex(where: { $0.id == id }), let reason = names[index].localStrike else { return }
        switch reason {
        case .skipped, .autoFiltered: break
        case .blockedBook: guard onUnblock?(id, .book) ?? true else { return }
        case .blockedCommon: guard onUnblock?(id, .common) ?? true else { return }
        }
        guard let current = names.firstIndex(where: { $0.id == id }) else { return }
        var updated = names
        updated[current].localStrike = nil
        updated[current].isSelected = updated[current].isPreselectedForReview
        names = updated
    }

    /// Lý do gạch của hàng luồng lọc local (chữ nhỏ cạnh badge, không gạch ngang). "Không phải name" chỉ ghi ⊘ + phạm vi để
    /// chừa chỗ cho chữ gốc. `autoReason`: luật lọc của "Name từ tiện ích" — tên luật dài thì cắt đuôi.
    private func strikeReasonLabel(_ reason: AIExtractedName.LocalStrike, autoReason: String?) -> some View {
        let text: String
        switch reason {
        case .skipped: text = "bỏ lần này"
        case .blockedBook: text = "riêng"
        case .blockedCommon: text = "chung"
        case .autoFiltered: text = NameSourceFilterRule.rule(rawValue: autoReason)?.shortTitle ?? "bị lọc"
        }
        let isBlocked = reason == .blockedBook || reason == .blockedCommon
        return HStack(spacing: 3) {
            if isBlocked { Image(systemName: "nosign") }
            Text(text).lineLimit(1)
        }
        .font(.system(size: 11))
        .foregroundColor(isBlocked ? Color.red.opacity(0.85) : Color.secondary)
        .fixedSize(horizontal: reason != .autoFiltered, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isBlocked ? "không phải name, \(text)" : text)
    }

    /// Chữ Hán của hàng — luồng lọc local gạch chân phần tiền tố / hậu tố đang áp (hàng gạch thì chữ trơn).
    private func keyText(_ item: AIExtractedName) -> Text {
        guard let affixHighlight, item.localStrike == nil else { return Text(verbatim: item.original) }
        return affixHighlight.keyText(item.original, meaning: item.suggestedMeaning,
                                      kind: LocalNameFilterAffixHighlight.kind(forCategoryLabel: item.category))
    }

    /// Nghĩa của hàng — như `keyText`.
    private func meaningText(_ item: AIExtractedName) -> Text {
        guard let affixHighlight, item.localStrike == nil else { return Text(verbatim: item.suggestedMeaning) }
        return affixHighlight.meaningText(item.suggestedMeaning, key: item.original,
                                          kind: LocalNameFilterAffixHighlight.kind(forCategoryLabel: item.category))
    }
}
