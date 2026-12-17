import SwiftUI

/// Ô tìm chương dạng viên thuốc của panel Mục lục (`ChapterTOCPanelHeader`), chữ gợi ý "Tìm kiếm N chương". Dùng lại
/// cho ô tìm của tab nhãn Khám phá, ngăn kéo chọn nguồn, màn Tìm kiếm và danh sách chương của sheet Hẹn giờ TTS
/// (`onSubmit` = phím Tìm trên bàn phím, `onClear` = sau khi bấm ⓧ xoá chữ, `focus` = nơi dùng tự bật bàn phím).
///
/// `sortToggle` (mục lục Reader 1.3.1371, truyện tranh 1.3.1373, sheet nghe 1.3.1376 — anh Bửu: "nút đảo thế chỗ nút kính lúp ấy"): nút đảo thứ tự ⇅ đứng **thay**
/// kính lúp ở đầu ô (chữ gợi ý vẫn "Tìm kiếm N chương"), mục lục đó bỏ hàng tiêu đề "Mục lục (N chương)".
struct ChapterTOCSearchField: View {
    /// Nút đảo thứ tự thế chỗ kính lúp.
    struct SortToggle {
        let isAscending: Bool
        let action: () -> Void
    }

    @Binding var text: String
    let placeholder: String
    let palette: ChapterTOCPalette
    var onSubmit: (() -> Void)? = nil
    var onClear: (() -> Void)? = nil
    var focus: FocusState<Bool>.Binding? = nil
    var sortToggle: SortToggle? = nil

    var body: some View {
        HStack(spacing: 8) {
            leadingIcon
            focusedField
            if !text.isEmpty {
                Button(action: {
                    text = ""
                    onClear?()
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(palette.secondaryText)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Xoá từ khoá")
            }
        }
        .padding(.leading, sortToggle == nil ? 14 : 2)
        .padding(.trailing, 14)
        .frame(height: 40)
        .background(palette.fieldFill, in: Capsule())
        .padding(.trailing, 6) // lề phải panel hẹp hơn (chừa vùng chạm nút sắp xếp) ⇒ bù cho ô tìm cân hai bên
    }

    /// Kính lúp, hoặc nút ⇅ (khung 36 — vùng chạm trọn chiều cao ô) khi có `sortToggle`.
    @ViewBuilder
    private var leadingIcon: some View {
        if let sortToggle {
            Button(action: sortToggle.action) {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.title)
                    .frame(width: 36, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(sortToggle.isAscending ? "Sắp xếp chương giảm dần" : "Sắp xếp chương tăng dần")
        } else {
            Image(systemName: "magnifyingglass")
                .foregroundColor(palette.secondaryText)
        }
    }

    @ViewBuilder
    private var focusedField: some View {
        if let focus {
            field.focused(focus)
        } else {
            field
        }
    }

    private var field: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundColor(palette.secondaryText))
            .textFieldStyle(.plain)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled() // từ khoá tên chương / tiện ích / nguồn, không phải câu văn
            .foregroundColor(palette.text)
            .submitLabel(.search)
            .onSubmit { onSubmit?() }
    }
}
