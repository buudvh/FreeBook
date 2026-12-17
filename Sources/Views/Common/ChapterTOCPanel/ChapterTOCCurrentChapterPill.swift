import SwiftUI

/// Viên **"về chương đang đọc"** ở góc dưới phải của mục lục Reader (`ReaderChapterListView+List`) và mục lục sheet nghe
/// (`TTSQuickChapterList`) — anh Bửu 2026-12-10 duyệt mockup: "nút về chương đang đọc hãy hiển thị tên chương đang đọc,
/// hạn chế 1 dòng và độ rộng, không cần icon". Chạm ⇒ danh sách cuộn chương đang đọc / đang nghe vào giữa (chỉ cuộn, không
/// đổi chương); bên gọi tự xoá chữ tìm trước khi cuộn.
///
/// - Chỉ hiện khi hàng của chương đó đã cuộn khuất (1.3.1267, anh Bửu: "nút về chương ở hai mục lục phải ẩn nếu chương đó
///   còn thấy được" — 1.3.1265 luôn có mặt); bên gọi đếm hàng bằng `ChapterTOCVisibleRows` và đặt viên qua
///   `ChapterTOCCurrentChapterPillSlot`. Hiện / ẩn **tức thì**, không hiệu ứng (1.3.1285, anh Bửu: mục lục giật mỗi lần viên
///   hiện / ẩn — 1.3.1267–1284 phóng / thu bằng lò xo); đừng thêm mờ dần (alpha < 1 trên lớp cha tắt nhoè của kính —
///   `FloatingGlassBackground`).
/// - Tên chương: bên gọi truyền tên **đã dịch** như chỗ hiện tên chương của màn; rỗng ⇒ "Chương N" (không "Ch. N" —
///   `ui-conventions.md`). Một dòng, viên rộng tối đa `maxWidthFraction` bề ngang vùng chứa, dài thì cắt đuôi "…", ngắn
///   thì viên co theo chữ.
/// - Nền kính `FloatingGlassBackground` dạng `Capsule` như pill của `FloatingActionMenu` (theo Cài đặt › Giao diện); chữ có
///   bóng mảnh để còn đọc được khi kính gần trong suốt. Gắn neo `.mediaDiscAnchor(.button)` như mọi nút nổi góc dưới phải.
/// - Bên gọi đặt viên bằng `overlay(alignment: .bottomTrailing)` và chừa `bottomContentInset` dưới danh sách để hàng cuối
///   cuộn lên khỏi viên. `edge: .leading` (mục lục Reader 1.3.1371 — anh Bửu: "chuyển nút nhảy đến chương đang đọc qua
///   trái"; mục lục truyện tranh 1.3.1373; cột nút ⤒ ⤓ `ChapterTOCJumpButtons` đứng bên phải): viên canh trái,
///   `overlay(alignment: .bottomLeading)`.
struct ChapterTOCCurrentChapterPill: View {
    /// Chiều cao viên — cùng chiều cao pill của `FloatingActionMenu`.
    static let height: CGFloat = 36
    static let trailingInset: CGFloat = 16
    static let bottomInset: CGFloat = 12
    /// Khoảng chừa dưới danh sách để hàng cuối không nằm dưới viên.
    static let bottomContentInset: CGFloat = height + bottomInset + 8
    /// Viên rộng tối đa 60% bề ngang vùng chứa (mockup đã duyệt).
    static let maxWidthFraction: CGFloat = 0.6

    let title: String
    let chapterIndex: Int
    /// Nền phía sau tối ⇒ kính tông tối (`FloatingGlassBackground.isDark`).
    let isDark: Bool
    /// Màu chữ + viền mảnh.
    let tint: Color
    let action: () -> Void
    /// Góc dưới đặt viên — mặc định phải.
    var edge: HorizontalEdge = .trailing

    /// Tên hiện trên viên: tên đã dịch, rỗng ⇒ "Chương N".
    static func label(title: String, chapterIndex: Int) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Chương \(chapterIndex + 1)" : trimmed
    }

    var body: some View {
        let label = Self.label(title: title, chapterIndex: chapterIndex)
        Button(action: action) {
            Text(label)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(tint)
                .shadow(color: .black.opacity(isDark ? 0.45 : 0.15), radius: 1.5, y: 0.5)
                .padding(.horizontal, 14)
                .frame(height: Self.height)
                .background {
                    FloatingGlassBackground(isDark: isDark, outline: tint, shape: AnyShape(Capsule()))
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Về chương đang đọc: \(label)")
        .mediaDiscAnchor(.button)
        // Khung rộng đúng 60% bề ngang vùng chứa, viên canh về `edge` bên trong: chữ ngắn ⇒ viên co theo chữ, phần trống
        // của khung không nhận chạm (không có nội dung vẽ) nên hàng phía dưới vẫn chạm được.
        .containerRelativeFrame(.horizontal, alignment: edge == .leading ? .leading : .trailing) { length, _ in
            length * Self.maxWidthFraction
        }
        .padding(edge == .leading ? .leading : .trailing, Self.trailingInset)
        .padding(.bottom, Self.bottomInset)
    }
}
