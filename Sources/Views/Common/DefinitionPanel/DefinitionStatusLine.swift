import SwiftUI

/// **Dòng trạng thái giữ chỗ** của các màn thêm / sửa kiểu panel Dịch (1.3.1210): luôn cao 18, một câu, chỉ thay chữ tại
/// chỗ — lỗi đỏ > cảnh báo cam > thông tin xám. Không có gì để báo ⇒ dòng trống vẫn giữ chỗ (luật thiết kế (1) ở
/// `ui-conventions.md`: không chèn / bớt dòng theo thao tác). Khuôn theo `DictEntryEditSheet.statusLineView`.
struct DefinitionStatusLine: View {
    enum Tone {
        case info
        case warning
        case error

        var color: Color {
            switch self {
            case .info: return .secondary
            case .warning: return .orange
            case .error: return .red
            }
        }

        var systemImage: String {
            switch self {
            case .info: return "info.circle"
            case .warning: return "exclamationmark.triangle.fill"
            case .error: return "exclamationmark.circle.fill"
            }
        }
    }

    let text: String?
    var tone: Tone = .info
    /// `nil` ⇒ icon mặc định của `tone`; chuỗi rỗng ⇒ không icon.
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            if let text, !text.isEmpty {
                let icon = systemImage ?? tone.systemImage
                if !icon.isEmpty {
                    Image(systemName: icon)
                }
                Text(text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .font(.caption)
        .foregroundColor(tone.color)
        .frame(maxWidth: .infinity, minHeight: 18, maxHeight: 18, alignment: .leading)
        .padding(.horizontal, 4)
    }
}
