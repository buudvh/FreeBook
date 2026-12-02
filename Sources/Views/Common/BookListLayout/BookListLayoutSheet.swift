import SwiftUI

/// Sheet nhỏ đổi kiểu hiển thị cho **một** scope: mở từ menu "…" của Kệ sách, nút tròn trên header Khám phá,
/// thanh điều hướng màn Thể loại và menu của Bộ sưu tập. Ghi thẳng vào `BookListLayoutPreferences`, nên danh
/// sách phía sau (vẫn thấy được vì sheet thấp) đổi ngay khi bấm.
///
/// Khám phá truyền `showsExploreSizes: true` ⇒ thêm nhóm "Trang Khám phá" (`ExploreLayoutSizePicker`, 1.3.823: hàng chọn
/// bố cục + một thanh cỡ của bố cục đang chọn): sheet cao vừa nội dung (`.fittedSheet`, 1.3.1209), kéo lên được, nội
/// dung cuộn — phần trên vẫn thấy trang để xem cỡ đổi ngay.
struct BookListLayoutSheet: View {
    let scope: BookListLayoutScope
    var showsExploreSizes: Bool = false

    /// "Mờ bìa NSFW" (1.3.1019) — khoá chung cả app (`NsfwCoverBlurModifier`), không theo scope; cũng ở Cài đặt › Nội dung
    /// nhạy cảm. Đặt góc phải hàng tiêu đề (anh Bửu chọn mockup A) nên sheet không cao thêm.
    @AppStorage(NsfwCoverBlurModifier.defaultsKey) private var blursNsfwCovers = false

    var body: some View {
        if showsExploreSizes {
            ScrollView {
                content
                    .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước là
            // nửa màn). Lần đầu 450 (tính theo phần tử): lề 20 · tiêu đề 40 · 16 · chọn kiểu 32 · 16 · thanh "Cỡ dòng" 58
            // · 16 · nhóm "Trang Khám phá" 185 (vạch 1 · 16 · tiêu đề 22 · 16 · hàng bố cục 32 · 16 · thanh "Cỡ" 58 · 8 ·
            // ghi chú 16) · 16 · lề 20 · vạch home 34 ≈ 453. Khoá riêng theo scope; từ lần sau mở đúng số đã nhớ.
            .fittedSheet("Kiểu hiển thị danh sách · Khám phá · \(scope.rawValue)", fallbackHeight: 450)
            .presentationContentInteraction(.scrolls)
            .presentationDragIndicator(.visible)
        } else {
            content
                .padding(20)
                // Cao vừa nội dung (1.3.1209; trước là nấc cố định 268). Lần đầu 218 (tính theo phần tử): lề 20 · tiêu đề
                // 40 · 16 · chọn kiểu 32 · 16 · thanh "Cỡ dòng" 58 · 16 · lề 20; Video / Âm thanh thêm dòng ghi chú 16 + 16
                // ⇒ 250. Không cộng vạch home: cách đo `.content` lấy đúng chiều cao nội dung, nấc `.height` không gồm vạch
                // home (hệ thống tự cộng). Khoá theo scope (dòng ghi chú khác nhau); từ lần sau mở đúng số đã đo.
                .fittedSheet(
                    "Kiểu hiển thị danh sách · \(scope.rawValue)",
                    fallbackHeight: compactFallbackHeight,
                    measuring: .content
                )
                .presentationDragIndicator(.visible)
        }
    }

    /// Chiều cao lần đầu của bản gọn (không nhóm Khám phá) — phép cộng ở comment chỗ gắn `.fittedSheet`.
    private var compactFallbackHeight: CGFloat {
        scope == .video || scope == .audio ? 250 : 218
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kiểu hiển thị")
                        .font(.headline)
                    Text("Áp cho: \(scope.label)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer(minLength: 8)
                Text("Mờ bìa NSFW")
                    .font(.subheadline)
                    .lineLimit(1)
                Toggle("Mờ bìa NSFW", isOn: $blursNsfwCovers)
                    .labelsHidden()
            }

            BookListLayoutControls(scope: scope)

            if scope == .video {
                Text("Loại Video có bìa ngang 16:9.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else if scope == .audio {
                Text("Loại Âm thanh có bìa vuông 1:1.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if showsExploreSizes {
                exploreSizes
            }

            Spacer(minLength: 0)
        }
    }

    private var exploreSizes: some View {
        VStack(alignment: .leading, spacing: 16) {
            Divider()
            Text("Trang Khám phá")
                .font(.headline)
            ExploreLayoutSizePicker(scope: scope)
        }
    }
}
