import SwiftUI

/// So nghĩa ở thẻ duyệt name (`ReaderAINameReviewCardView`, cả luồng lọc name local lẫn AI) — anh Bửu 2026-12-05: "thêm so
/// sánh nghĩa của kết quả thu được với của vp/name cao nhất đang áp dụng … Thêm option chọn/bỏ chọn nghĩa khác, từ mới, tất
/// cả", mockup https://claude.ai/artifact/1Wa6YRT7dqDbyJroLRHQw3. Luật so ở `AIExtractedName+MeaningComparison`.
///
/// - Dòng nghĩa của hàng khác nghĩa: "<nghĩa mới> · đang: <nghĩa đang dùng>" trên **một** dòng (cắt đuôi) — hàng giữ hai
///   dòng cao cố định, không chèn thêm dòng.
/// - Menu "Chọn ⌄" thay nút "Chọn hết / Bỏ chọn": ba nhóm nghĩa khác · từ mới · tất cả, mỗi nhóm "Chọn … (số)" / "Bỏ chọn …".
///   Như nút cũ: áp lên các hàng **đang hiện** (ô tìm + chip loại) và bỏ qua hàng gạch; Lưu vẫn lưu mọi mục đang chọn.
/// - Nút "?" cạnh "Tên riêng (N)" giải thích thứ tự ưu tiên + ba nhóm (luật UI: giải thích nằm sau "?", không viết ra màn).
extension ReaderAINameReviewCardView {
    enum SelectionGroup: CaseIterable {
        case differentMeaning
        case newName
        case all

        var title: String {
            switch self {
            case .differentMeaning: return "nghĩa khác"
            case .newName: return "từ mới"
            case .all: return "tất cả"
            }
        }

        func contains(_ item: AIExtractedName) -> Bool {
            switch self {
            case .differentMeaning: return item.meaningStatus == .different
            case .newName: return item.meaningStatus == .new
            case .all: return true
            }
        }
    }

    /// Chỉ số các hàng chọn được (không gạch) đang hiện thuộc nhóm.
    private func indices(of group: SelectionGroup, visible: Set<UUID>?) -> [Int] {
        let current = names
        return selectableVisibleIndices(visible).filter { group.contains(current[$0]) }
    }

    /// Chọn / bỏ chọn cả nhóm, ghi `names` một lần. Tập hàng đang hiện tính lại lúc bấm (không dùng bản của lượt vẽ trước).
    private func setSelection(_ selected: Bool, group: SelectionGroup) {
        let targets = indices(of: group, visible: visibleNameIDs(activeFilter: activeCategoryFilter))
        guard !targets.isEmpty else { return }
        var updated = names
        for index in targets {
            updated[index].isSelected = selected
        }
        names = updated
    }

    /// Menu "Chọn ⌄" ở đầu thẻ. Số trong "Chọn … (N)" = số hàng chọn được đang hiện của nhóm; nhóm rỗng ⇒ hai mục mờ.
    func selectionMenu(visible: Set<UUID>?) -> some View {
        Menu {
            ForEach(SelectionGroup.allCases, id: \.self) { group in
                let count = indices(of: group, visible: visible).count
                Section {
                    Button("Chọn \(group.title) (\(count))") { setSelection(true, group: group) }
                        .disabled(count == 0)
                    Button("Bỏ chọn \(group.title)") { setSelection(false, group: group) }
                        .disabled(count == 0)
                }
            }
        } label: {
            HStack(spacing: 3) {
                Text("Chọn")
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
            .font(.system(size: 11))
            .lineLimit(1)
            .fixedSize()
        }
        .menuOrder(.fixed)
        .disabled(visible?.isEmpty == true)
        .accessibilityLabel("Chọn theo nhóm")
    }

    /// "?" cạnh "Tên riêng (N)".
    var meaningCompareHelp: some View {
        SectionHelpButton(
            accessibilityLabel: "Giải thích so nghĩa",
            paragraphs: [
                "Mỗi name được so với nghĩa **đang dùng khi dịch**, lấy ở từ điển cao nhất có name đó: Name riêng › Name Chung › Name gốc › VP riêng › VP Chung › VP gốc. Chỉ so vế đầu (bộ dịch chỉ dùng vế đầu); khác chữ hoa / thường không tính là khác.",
                "**KHÁC**: đã có nhưng nghĩa khác ⇒ chọn sẵn; sau \"đang:\" là nghĩa đang dùng. Từ mới (không NE / VP): chọn sẵn. Trùng nghĩa: không chọn.",
                "Menu **Chọn** áp lên các name đang hiện (theo ô tìm và chip loại nếu có), bỏ qua hàng đã gạch."
            ]
        )
    }

    /// Đuôi dòng nghĩa của hàng khác nghĩa: " · đang: <nghĩa đang dùng>" ("· đang:" màu nhóm khác nghĩa, nghĩa đang dùng theo
    /// màu dòng). Hàng khác ⇒ `Text` rỗng.
    func appliedMeaningSuffix(_ item: AIExtractedName) -> Text {
        guard item.meaningDiffers, let applied = item.appliedMeaning else { return Text(verbatim: "") }
        return Text(verbatim: " · đang: ").foregroundColor(ReaderAINameReviewBadges.differentMeaningColor)
            + Text(verbatim: applied)
    }
}
