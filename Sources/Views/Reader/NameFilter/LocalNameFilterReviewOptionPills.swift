import SwiftUI

/// Hàng **công tắc dạng viên thuốc** ở khối tuỳ chọn của màn Sửa từ khi mở từ màn duyệt Lọc name local (1.3.1181, bản gọn
/// anh Bửu duyệt 2026-12-01: "thiết kế giao diện sửa từ gọn lại chút" — thay hai hàng công tắc "Nới đoán tên Latin" /
/// "Áp dụng tiền tố, hậu tố" riêng): "✓ Tiền tố" · "✓ Hậu tố" (1.3.1187 — trước là một viên "Tiền tố, hậu tố") · "Nới
/// Latin" (chỉ khi truyện bật "Ưu tiên tên Latin") · một nút `?` cho cả khối · nhãn vàng "đoán" khi nghĩa hiện tại do máy
/// đoán · nút tròn ⚙ (màn Quản lý tiền tố, hậu tố) cuối hàng. Hàng không vừa ⇒ nhãn ngắn "Tiền" · "Hậu" · "Nới".
///
/// Mọi công tắc áp **chỉ cho name đang sửa**, gạt là màn duyệt ghép lại nghĩa ngay (nghĩa đã tự sửa cũng đổi theo):
/// - "Tiền tố" / "Hậu tố" (anh Bửu: "Thêm công tắc áp dụng tiền tố hậu tố trong sửa của mỗi từ, thay đổi là áp dụng theo
///   công tắc ngay", rồi "Cho bật/tắt tiền tố hậu tố riêng"): tắt ⇒ ghép như danh sách đó rỗng (tắt Hậu tố: 陈长老 ⇒ "Trần
///   Trưởng Lão"), gói tạm nhớ (`LocalNameFilterDraft.AutoMeaning.usesPrefixes` / `usesSuffixes`);
/// - "Nới Latin" (mockup N6 2026-11-28): lõi tên kiểu Latin chỉ cần ½ số chữ là chữ phiên âm.
/// Trạng thái giữ ở `@State` (ngữ cảnh màn duyệt không phát thay đổi); mỗi lần gạt ⇒ callback.
struct LocalNameFilterReviewOptionPills: View {
    typealias Flavor = LocalNameFilterAffixListFlavor

    /// Giá trị mở đầu; `nil` = không có viên thuốc đó.
    let switches: LocalNameFilterDraft.AffixSwitches?
    let loosensLatin: Bool?
    /// Nghĩa hiện tại của name đang sửa do máy đoán.
    let isGuessed: Bool
    let onAffixSwitchChange: (Flavor, Bool) -> Void
    let onLooseChange: (Bool) -> Void
    let onManage: () -> Void

    @State private var prefixesOn: Bool
    @State private var suffixesOn: Bool
    @State private var looseOn: Bool

    /// Một nút `?` cho cả khối (Loại, hai công tắc, hàng Tiền / Hậu) — bản gọn bỏ `?` riêng của từng hàng.
    private static let helpParagraphs: [String] = [
        "**Loại**: đổi nhóm của name này trong lượt duyệt — badge, chip lọc và loại gợi ý cho tiền tố / hậu tố đổi theo; nghĩa do máy ghép được ghép lại theo nhóm mới. Lần lọc sau không nhớ lựa chọn này.",
        "**Tiền tố** / **Hậu tố**: hai công tắc riêng, chỉ áp cho name đang sửa. Bật ⇒ nghĩa ghép theo danh sách đó (tiền tố: lão / tiểu…; hậu tố: danh xưng, đuôi địa danh…); tắt ⇒ ghép như không có danh sách đó (tắt Hậu tố: 陈长老 ⇒ Trần Trưởng Lão). Nút **Nhật** / **Anh** chỉ phiên âm phần lõi, bỏ tiền tố / hậu tố của phía đang bật rồi gắn lại nghĩa của chúng. Phần **gạch chân màu nhấn** ở hàng chữ gốc là tiền tố / hậu tố đang được áp.",
        "**Nới Latin**: chỉ áp cho name đang sửa — lõi tên kiểu Latin chưa có trong từ điển được máy đoán khi một nửa số chữ là chữ phiên âm (nhãn **đoán**).",
        "Gạt công tắc là ghép lại ngay; nghĩa đã tự sửa cũng đổi theo — bấm Cập nhật để sửa lại. Gói tạm nhớ lựa chọn.",
        "**Tiền / Hậu**: chip ✓ là mục có sẵn nằm trong name (chạm để sửa), ● là mục đang dùng để ghép nghĩa, **+ 陈** thêm đúng đoạn đó, **+ Thêm** mở với cả cụm để thu hẹp bằng ‹ ›. Thêm mới mặc định riêng truyện (**R**). Nút ⚙ mở màn Quản lý tiền tố, hậu tố (xoá, xem cả hai phạm vi)."
    ]

    init(
        switches: LocalNameFilterDraft.AffixSwitches?,
        loosensLatin: Bool?,
        isGuessed: Bool,
        onAffixSwitchChange: @escaping (Flavor, Bool) -> Void,
        onLooseChange: @escaping (Bool) -> Void,
        onManage: @escaping () -> Void
    ) {
        self.switches = switches
        self.loosensLatin = loosensLatin
        self.isGuessed = isGuessed
        self.onAffixSwitchChange = onAffixSwitchChange
        self.onLooseChange = onLooseChange
        self.onManage = onManage
        _prefixesOn = State(initialValue: switches?.prefixes ?? true)
        _suffixesOn = State(initialValue: switches?.suffixes ?? true)
        _looseOn = State(initialValue: loosensLatin ?? false)
    }

    var body: some View {
        // Máy hẹp (hàng đủ ba viên + "đoán" không vừa) ⇒ nhãn ngắn "Tiền" · "Hậu" · "Nới"; trợ năng vẫn đọc tên đủ.
        ViewThatFits(in: .horizontal) {
            row(compact: false)
            row(compact: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(compact: Bool) -> some View {
        HStack(spacing: 6) {
            if switches != nil {
                pill("Tiền tố", short: "Tiền", compact: compact, isOn: prefixesOn) {
                    prefixesOn.toggle()
                    onAffixSwitchChange(.prefix, prefixesOn)
                }
                pill("Hậu tố", short: "Hậu", compact: compact, isOn: suffixesOn) {
                    suffixesOn.toggle()
                    onAffixSwitchChange(.suffix, suffixesOn)
                }
            }
            if loosensLatin != nil {
                pill("Nới Latin", short: "Nới", compact: compact, isOn: looseOn) {
                    looseOn.toggle()
                    onLooseChange(looseOn)
                }
            }
            SectionHelpButton(
                accessibilityLabel: "Giải thích tuỳ chọn của name",
                paragraphs: Self.helpParagraphs.map { LocalizedStringKey($0) }
            )
            Spacer(minLength: 4)
            if isGuessed { guessBadge }
            manageButton
        }
    }

    /// Viên thuốc bật / tắt kiểu chip lọc của app: bật ⇒ "✓ …" chữ màu nhấn, nền nhấn mờ, viền nhấn; tắt ⇒ nền xám mờ.
    /// `compact` ⇒ nhãn `short` (hàng không vừa); trợ năng luôn đọc `title`.
    private func pill(
        _ title: String,
        short: String,
        compact: Bool,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        let label = compact ? short : title
        return Button(action: action) {
            Text(verbatim: isOn ? "✓ " + label : label)
                .font(.footnote)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .foregroundColor(isOn ? .accentColor : .secondary)
                .background(Capsule().fill(isOn ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12)))
                .overlay(Capsule().stroke(isOn ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? "Bật" : "Tắt")
    }

    /// Nút tròn ⚙ — cùng dáng nút Quản lý nghĩa từ của màn Sửa từ (`slider.horizontal.3`), viền + icon màu nhấn.
    private var manageButton: some View {
        Button(action: onManage) {
            Image(systemName: "slider.horizontal.3")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.accentColor)
                .frame(width: 32, height: 32)
                .background(Color.primary.opacity(0.12))
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Color.accentColor.opacity(0.7), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Quản lý tiền tố, hậu tố")
    }

    /// Cùng kiểu nhãn "đoán" của hàng màn duyệt (`ReaderAINameReviewBadges`: chữ vàng, viền vàng mờ).
    private var guessBadge: some View {
        Text("đoán")
            .font(.system(size: 11, weight: .bold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundColor(.yellow)
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.yellow.opacity(0.7), lineWidth: 0.8))
            .fixedSize()
            .accessibilityLabel("nghĩa hiện tại do máy đoán")
    }
}
