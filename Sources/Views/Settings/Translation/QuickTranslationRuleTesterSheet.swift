import SwiftUI

/// Sheet **"Thử rule"** mở từ hàng pill ở đầu danh sách rule (`QuickTranslationRuleTesterPill`, cả ba phạm vi): tiêu đề
/// trái "Thử rule", ô nhập câu, KẾT QUẢ, RULE ĐÃ KHỚP (dòng · offset · bộ, mẫu, nguồn → kết quả). Ruột chung với trang
/// "Thử nhanh một câu" (`QuickTranslationRuleTesterPanel`), áp bộ rule theo `scope` của danh sách đang mở.
///
/// Chỗ trình bày bọc `Group { … }.appGlassSheet()` (chuẩn sheet kính); nấc (`.fittedSheet`) + thanh kéo nằm ở đây.
struct QuickTranslationRuleTesterSheet: View {
    let scope: QuickTranslationRuleScope
    /// Truyện đang đọc khi danh sách chung / tên chương mở từ Reader ⇒ thử kèm bộ riêng của truyện đó.
    var contextBookId: String? = nil

    var body: some View {
        NavigationStack {
            Form { Group {
                QuickTranslationRuleTesterPanel(scope: scope, contextBookId: contextBookId)
            }.glassSheetRows() }
            .pageTitle("Thử rule")
            // Cao vừa nội dung (1.3.1209, anh Bửu: "sửa luôn tất cả sheet … lần sau mở thẳng theo chiều cao"; trước 60%
            // màn). Lần đầu 290 (tính theo phần tử lúc mở): tiêu đề 56 · khoảng trên 20 · tiêu đề nhóm 35 · ô nhập câu 98
            // · nút "Chạy thử" 44 · vạch home 34 ≈ 287. Kết quả + rule đã khớp hiện sau khi chạy ⇒ cuộn (không đổi nấc khi
            // đang mở); từ lần sau mở đúng số đã nhớ.
            .fittedSheet("Thử rule", fallbackHeight: 290)
        }
        .presentationDragIndicator(.visible)
    }
}
