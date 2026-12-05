import SwiftUI

/// Sắp xếp của thẻ duyệt name (`ReaderAINameReviewCardView`): kiểu sắp, menu ⇅ và phép sắp. Tách khỏi thẻ để thẻ giữ dưới
/// 400 dòng. Danh sách **chỉ** sắp lại lúc mở thẻ (`onAppear`) hoặc khi chọn ở menu — tích / bỏ tích, sửa nghĩa, cờ NE / VP
/// tra lại không làm hàng nhảy chỗ.
extension ReaderAINameReviewCardView {
    public enum SortMode {
        case selectedFirst
        case alphabetical
        /// "Nhiều lần nhất": số lần giảm dần, rồi chữ Hán tăng dần (đúng thứ tự bộ lọc name local trả).
        case mostFrequent
        /// "Mới, khác nghĩa trước" (mặc định **cả hai** luồng, kể cả khi mở lại gói tạm — anh Bửu 2026-12-05: "mặc định sắp
        /// xếp hãy cho từ mới trước từ khác nghĩa trước từ còn lại"): từ mới (không badge NE / VP) → khác nghĩa (badge KHÁC,
        /// `AIExtractedName.meaningStatus`) → trùng nghĩa; mỗi nhóm số lần giảm dần, hoà thì chữ Hán tăng dần.
        /// Vd 炽翎 735 → 赤玄子 43 → 林动 (VP, KHÁC) 42 → 李印生 (NE) 4284. Thay "Chưa có trước" (2026-11-27 – 1.3.1240:
        /// hai nhóm chưa có / đã có, luồng AI mặc định "Đã chọn trước").
        case newThenDifferentFirst
    }

    /// "Nhiều lần nhất" chỉ có trong menu ở luồng lọc local (`showsCategoryFilter`) hoặc khi thẻ mở với kiểu đó — tên của
    /// luồng AI thường chỉ có một lần.
    var offersFrequencySorts: Bool {
        showsCategoryFilter || initialSortMode == .mostFrequent
    }

    var sortChipLabel: String {
        switch sortMode {
        case .selectedFirst: return "Đã chọn"
        case .alphabetical: return "A-Z"
        case .mostFrequent: return "Nhiều lần"
        case .newThenDifferentFirst: return "Mới trước"
        }
    }

    /// Nút ⇅ trên đầu thẻ: menu các kiểu sắp + "Sắp xếp lại ngay".
    var sortMenu: some View {
        Menu {
            sortMenuButton(.newThenDifferentFirst, title: "Mới, khác nghĩa trước")
            if offersFrequencySorts {
                sortMenuButton(.mostFrequent, title: "Nhiều lần nhất")
            }
            sortMenuButton(.selectedFirst, title: "Đã chọn trước")
            sortMenuButton(.alphabetical, title: "Từ A → Z (Hán Việt)")

            Divider()

            Button {
                applySorting()
            } label: {
                Label("Sắp xếp lại ngay", systemImage: "arrow.up.arrow.down")
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "arrow.up.arrow.down")
                Text(sortChipLabel)
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(Color(red: 90/255.0, green: 170/255.0, blue: 255/255.0))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.white.opacity(0.08))
            .cornerRadius(6)
        }
    }

    /// Một mục của menu sắp xếp: chọn ⇒ sắp lại ngay; kiểu đang dùng có dấu ✓.
    private func sortMenuButton(_ mode: SortMode, title: String) -> some View {
        Button {
            sortMode = mode
            applySorting()
        } label: {
            HStack {
                Text(title)
                if sortMode == mode {
                    Image(systemName: "checkmark")
                }
            }
        }
    }

    /// Thứ hạng nhóm của kiểu "Mới, khác nghĩa trước": từ mới 0, khác nghĩa 1, trùng nghĩa 2.
    private static func reviewRank(_ item: AIExtractedName) -> Int {
        switch item.meaningStatus {
        case .new: return 0
        case .different: return 1
        case .same: return 2
        }
    }

    /// Sắp cả `names` (kể cả mục đang bị ô tìm / chip ẩn) theo `sortMode`.
    func applySorting() {
        switch sortMode {
        case .mostFrequent:
            names.sort { (a, b) -> Bool in
                if a.occurrenceCount != b.occurrenceCount {
                    return a.occurrenceCount > b.occurrenceCount
                }
                return a.original < b.original
            }
        case .newThenDifferentFirst:
            names.sort { (a, b) -> Bool in
                let aRank = Self.reviewRank(a)
                let bRank = Self.reviewRank(b)
                if aRank != bRank {
                    return aRank < bRank
                }
                if a.occurrenceCount != b.occurrenceCount {
                    return a.occurrenceCount > b.occurrenceCount
                }
                return a.original < b.original
            }
        case .selectedFirst:
            names.sort { (a, b) -> Bool in
                if a.isSelected != b.isSelected {
                    return a.isSelected && !b.isSelected
                }
                let aStr = a.suggestedMeaning.isEmpty ? a.original : a.suggestedMeaning
                let bStr = b.suggestedMeaning.isEmpty ? b.original : b.suggestedMeaning
                return aStr.localizedStandardCompare(bStr) == .orderedAscending
            }
        case .alphabetical:
            names.sort { (a, b) -> Bool in
                let aStr = a.suggestedMeaning.isEmpty ? a.original : a.suggestedMeaning
                let bStr = b.suggestedMeaning.isEmpty ? b.original : b.suggestedMeaning
                return aStr.localizedStandardCompare(bStr) == .orderedAscending
            }
        }
    }
}
