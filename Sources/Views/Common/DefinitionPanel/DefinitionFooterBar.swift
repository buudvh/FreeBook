import SwiftUI

/// Hàng cuối của panel Dịch, màn Sửa từ và các màn thêm / sửa kiểu panel Dịch (1.3.1210): cụm tuỳ chọn bên trái (NE | VP |
/// PN, R | C, công tắc…) + nút đặc **cỡ thường** bên phải (`AppFilledButtonStyle`, cao 44, ôm chữ). Hàng canh **mép trên**
/// (`alignment: .top`): mép trên nút bằng mép trên cụm nút nhỏ (cao 32), phần dư của nút thò xuống dưới — anh Bửu: "nút lưu
/// ở màn dịch nhỏ quá, cứ để to như thường, chỉ cần phần cạnh trên bằng với NE/VP R/C" (trước: 1.3.1205 nút 44 canh giữa ⇒
/// "phình" cả trên lẫn dưới; 1.3.1207 nút gọn 32 ⇒ "nhỏ quá"). Hàng cao cố định 44.
/// `tint` = màu nền nút (mặc định màu nhấn; nút xoá dùng `.red`).
struct DefinitionFooterBar<Leading: View>: View {
    let title: String
    var systemImage: String = "checkmark"
    /// Icon tài sản (`AppGlyph`, vd ⧉ của nút "Copy") thay cho `systemImage`.
    var glyph: AppGlyph? = nil
    var tint: Color? = nil
    var isEnabled = true
    let action: () -> Void
    @ViewBuilder var leading: () -> Leading

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            leading()
            Spacer(minLength: 4)
            Button(action: action) {
                Label {
                    Text(title)
                } icon: {
                    if let glyph {
                        glyph.image(size: 17)
                    } else {
                        Image(systemName: systemImage)
                    }
                }
            }
            .buttonStyle(AppFilledButtonStyle(color: tint ?? .accentColor, fullWidth: false))
            .disabled(!isEnabled)
        }
        .frame(height: 44, alignment: .top)
    }
}

extension DefinitionFooterBar where Leading == EmptyView {
    init(
        title: String,
        systemImage: String = "checkmark",
        glyph: AppGlyph? = nil,
        tint: Color? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title, systemImage: systemImage, glyph: glyph, tint: tint, isEnabled: isEnabled, action: action
        ) { EmptyView() }
    }
}
