import SwiftUI

/// Icon trạng thái khoá ở mép phải hàng chương, dùng chung cho mọi mục lục: ổ khoá cam = đang khoá, chìa khoá xám = trả phí
/// đã mở khoá, miễn phí = không vẽ gì. Có chỗ riêng ngoài tên chương nên tên dài bị cắt vẫn thấy.
struct ChapterAccessIcon: View {
    let access: ChapterAccess
    var secondaryColor: Color = .secondary

    var body: some View {
        switch access {
        case .free:
            EmptyView()
        case .locked:
            icon("lock.fill", color: .orange, label: "Chương đang khoá")
        case .purchased:
            icon("key.fill", color: secondaryColor, label: "Chương trả phí đã mở khoá")
        }
    }

    private func icon(_ systemName: String, color: Color, label: String) -> some View {
        Image(systemName: systemName)
            .font(.caption)
            .foregroundColor(color)
            .frame(width: 16)
            .accessibilityLabel(label)
    }
}
