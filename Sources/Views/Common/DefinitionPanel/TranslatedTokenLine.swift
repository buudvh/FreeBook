import SwiftUI

/// **Hàng nghĩa** dưới hàng chữ gốc của panel Dịch (Reader + truyện tranh), panel Xoá từ rác và màn Sửa từ / Thêm từ
/// (anh Bửu duyệt mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX, 2026-12-05): các token nối thành **một câu
/// viết liền** (luật nối ở `TranslatedTokenLineFormatter`), phần đang chọn là **một dải tô liền** — màu nhấn 25 %, góc
/// vuông, phủ cả dấu cách giữa các token, bắt đầu đúng mép trái chữ đầu và dừng đúng mép phải chữ cuối. Trước đó mỗi token
/// một ô bo 5, đệm 4 pt, cách nhau 2 pt, token chọn in đậm.
///
/// - Vẫn **một dòng cao 24, cuộn ngang**, tự cuộn tới phần đang chọn (luật "thành phần cố định" của panel).
/// - Không in đậm phần chọn (anh chọn "Bỏ" ở mockup): chữ đậm làm mọi chữ phía sau xô sang mỗi lần đổi phần chọn.
/// - Chạm một chữ = chọn trọn token chứa nó, như trước.
/// - Token nghĩa rỗng không chiếm chỗ; chọn mỗi nó ⇒ vạch dọc 4 pt màu nhấn 60 % đúng chỗ của nó.
struct TranslatedTokenLine: View {
    let tokens: [TranslationWordToken]
    let selection: NSRange
    /// Chữ đang chọn; chữ khác cùng màu, mờ 50 %. Panel nền tối truyền `.white`.
    var foreground: Color = .primary
    /// Gạch chân màu nhấn (tiền tố / hậu tố đang áp ở màn Sửa từ của Lọc name).
    var underlines: ((TranslationWordToken) -> Bool)? = nil
    /// Tăng để buộc cuộn lại tới phần chọn (panel Dịch: bấm chip rule).
    var scrollTrigger: Int = 0
    let onSelect: (TranslationWordToken) -> Void

    private static let fontSize: CGFloat = 13
    private static let markerId = "token-line-marker"

    var body: some View {
        let line = TranslatedTokenLineFormatter.line(for: tokens, selection: selection)
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(line.segments) { segment in
                        segmentView(segment)
                    }
                    if line.trailingMarker {
                        markerBar.padding(.leading, 2).id(Self.markerId)
                    }
                }
            }
            .onChange(of: selection) { _, _ in scroll(proxy, to: line) }
            .onChange(of: scrollTrigger) { _, _ in scroll(proxy, to: line) }
            .onChange(of: tokens.map(\.id)) { _, _ in scroll(proxy, to: line) }
            .onAppear {
                scroll(proxy, to: line, animated: false)
                // Token có thể về sau khi mở (tra nền) — cuộn lại thêm hai nhịp như trước.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { scroll(proxy, to: currentLine) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { scroll(proxy, to: currentLine) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 24, maxHeight: 24, alignment: .leading)
    }

    private var currentLine: TranslatedTokenLineFormatter.Line {
        TranslatedTokenLineFormatter.line(for: tokens, selection: selection)
    }

    private func segmentView(_ segment: TranslatedTokenLineFormatter.Segment) -> some View {
        HStack(spacing: 0) {
            if segment.hasLeadingSpace {
                Text(verbatim: " ")
                    .font(.system(size: Self.fontSize))
                    .padding(.vertical, 1)
                    .background(segment.isLeadingSpaceSelected ? Self.band : Color.clear)
                    .overlay { if segment.carriesMarker { markerBar } }
            } else if segment.carriesMarker {
                markerBar.padding(.trailing, 2)
            }
            Text(verbatim: segment.text)
                .font(.system(size: Self.fontSize))
                .underline(underlines?(segment.token) == true, color: .accentColor)
                .foregroundColor(segment.isSelected ? foreground : foreground.opacity(0.5))
                .padding(.vertical, 1)
                .background(segment.isSelected ? Self.band : Color.clear)
                .contentShape(Rectangle())
                .onTapGesture { onSelect(segment.token) }
        }
        .id(segment.id)
    }

    private static var band: Color { Color.accentColor.opacity(0.25) }

    /// Vạch của token nghĩa rỗng đang được chọn một mình — hẹp để không đè chữ hai bên.
    private var markerBar: some View {
        Rectangle()
            .fill(Color.accentColor.opacity(0.6))
            .frame(width: 4, height: 17.5)
            .accessibilityLabel("Token nghĩa rỗng đang chọn")
    }

    private func scroll(_ proxy: ScrollViewProxy, to line: TranslatedTokenLineFormatter.Line, animated: Bool = true) {
        let action = {
            if let id = line.scrollTargetId {
                proxy.scrollTo(id, anchor: .center)
            } else if line.trailingMarker {
                proxy.scrollTo(Self.markerId, anchor: .center)
            }
        }
        if animated { withAnimation { action() } } else { action() }
    }
}
