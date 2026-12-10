import SwiftUI

/// Hàng chip lọc kiểu trang web ở màn duyệt một bộ name (mockup N4): "Tất cả N · Giữ N · Bị loại N · <từng lý do> N".
/// Chip lý do chỉ hiện khi có ≥ 1 hàng bị luật đó loại. Như chip loại của Lọc name local, chip **chỉ ẩn hàng** — số ở
/// đầu thẻ và nút Lưu vẫn tính cả danh sách. Cao cố định một dòng, cuộn ngang.
struct NameSourceReviewChipBar: View {
    enum Chip: Hashable {
        case kept
        case removed
        case rule(NameSourceFilterRule)

        func matches(_ item: AIExtractedName) -> Bool {
            switch self {
            case .kept: return item.localStrike == nil
            case .removed: return item.localStrike != nil
            case .rule(let rule): return item.localStrike == .autoFiltered && item.autoFilterReason == rule.rawValue
            }
        }
    }

    let names: [AIExtractedName]
    /// Chip đang chọn (`nil` = Tất cả).
    let active: Chip?
    let onSelect: (Chip?) -> Void

    var body: some View {
        let counts = Self.ruleCounts(names)
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                chip("Tất cả", count: names.count, selected: active == nil) { onSelect(nil) }
                chip("Giữ", count: names.filter { Chip.kept.matches($0) }.count, selected: active == .kept) {
                    onSelect(.kept)
                }
                chip("Bị loại", count: names.filter { Chip.removed.matches($0) }.count, selected: active == .removed) {
                    onSelect(.removed)
                }
                ForEach(NameSourceFilterRule.allCases.filter { (counts[$0] ?? 0) > 0 }, id: \.self) { rule in
                    chip(rule.shortTitle, count: counts[rule] ?? 0, selected: active == .rule(rule)) {
                        onSelect(.rule(rule))
                    }
                }
            }
        }
        .frame(height: 30)
    }

    /// Số hàng đang gạch theo từng luật.
    private static func ruleCounts(_ names: [AIExtractedName]) -> [NameSourceFilterRule: Int] {
        var counts: [NameSourceFilterRule: Int] = [:]
        for item in names where item.localStrike == .autoFiltered {
            if let rule = NameSourceFilterRule.rule(rawValue: item.autoFilterReason) {
                counts[rule, default: 0] += 1
            }
        }
        return counts
    }

    /// Chip theo kiểu `ExtensionKindFilterBar`: chọn ⇒ chữ màu nhấn, nền nhấn mờ, viền nhấn.
    private func chip(_ title: String, count: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("\(title) \(count)")
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .foregroundColor(selected ? .accentColor : .secondary)
                .background(selected ? Color.accentColor.opacity(0.18) : Color.clear, in: Capsule())
                .overlay(Capsule().stroke(selected ? Color.accentColor.opacity(0.6) : Color.secondary.opacity(0.35)))
        }
        .buttonStyle(.plain)
    }
}
