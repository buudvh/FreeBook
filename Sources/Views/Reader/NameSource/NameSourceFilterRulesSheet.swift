import SwiftUI

/// Sheet "Luật lọc" của "Name từ tiện ích" — mockup N5 (plan `2026-12-10-plan-name-extension.md`). Sheet đo trước kính,
/// trình bày từ **gốc** màn "Name từ tiện ích" (phủ lên màn duyệt, màn duyệt đứng yên). Mỗi luật một công tắc, ghi ngay
/// `NameSourceFilterSettingsStore` (chung mọi truyện); "Sai dạng" khoá bật. Đóng sheet ⇒ nơi trình bày áp lại luật cho
/// mọi bộ (`NameSourceSession.reapplyRules`, giữ chỉnh tay).
struct NameSourceFilterRulesSheet: View {
    @State private var enabled: Set<NameSourceFilterRule> = NameSourceFilterSettingsStore.enabledRules()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassSheetTitleBar("Luật lọc")
            GlassSheetSection {
                ForEach(NameSourceFilterRule.allCases, id: \.self) { rule in
                    Toggle(isOn: binding(for: rule)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.title)
                                .font(.subheadline)
                            if rule.isLocked {
                                Text("Luôn bật — dòng sai dạng không lưu được")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .disabled(rule.isLocked)
                    .glassSheetCell()
                }
            } header: {
                Text("Dòng bị loại hiện gạch kèm lý do, ↶ để phục hồi")
            }
            Text("Nhớ chung cho mọi tiện ích name. Đổi luật chỉ tính lại hàng gạch tự động — nghĩa đã sửa, hàng tự gạch tay hay đã phục hồi giữ nguyên.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassSheetContentPadding()
    }

    private func binding(for rule: NameSourceFilterRule) -> Binding<Bool> {
        Binding(
            get: { enabled.contains(rule) },
            set: { isOn in
                NameSourceFilterSettingsStore.setEnabled(isOn, rule: rule)
                enabled = NameSourceFilterSettingsStore.enabledRules()
            }
        )
    }
}
