import SwiftUI

/// Sheet **Mục lục** của sheet nghe mini (nút "Mục lục" của `TTSQuickControlSheet`), tách khỏi sheet Hẹn giờ · mục lục cũ
/// (2026-12-05, anh Bửu: "khi mở mục lục và hẹn giờ từ sheet nghe truyện mini, màn hình dưới luôn bị thu nhỏ lại, dẫn đến
/// khi đóng sheet có độ giật nhất định", rồi "tách hẳn màn hẹn giờ và màn mục lục ra" — duyệt mockup
/// https://claude.ai/artifact/EybPZ7G447FMUWmHk5RXrM). Hẹn giờ thành popup giữa màn (`TTSSleepTimerPopup`).
///
/// Bố cục như sheet mục lục Reader (`ReaderChapterListView`): header bìa (`TTSQuickChapterListHeader`, lề trên 20 như
/// Reader; chạm bìa ⇒ mở truyện đang đọc; số chương là viên "≡ N chương" dưới viên tiện ích) → ô tìm luôn hiện, nút đảo ⇅
/// **thế chỗ kính lúp** (`ChapterTOCSearchField.sortToggle`, như mục lục Reader) → danh sách (`TTSQuickChapterList`). Không
/// hàng "Mục lục (N chương)" (1.3.1376, anh Bửu: "bỏ phần Mục lục (xxx chương) trong mục lục sheet nghe truyện", "nút đảo
/// sắp xếp vào search như mục lục của reader"). Không nút ⚙ (Cài đặt TTS mở bằng "Giọng đọc" của sheet nghe), không thanh
/// tab, không hàng tên chương chạy chữ.
///
/// **Nấc cố định 0,88 — không `.large`, không đo** (cùng nấc mục lục Reader; nhóm "danh sách dài hơn màn" của
/// `ui-conventions.md`). Sheet cũ dùng `.fittedSheet("Hẹn giờ · mục lục TTS", 710)`: đầu dò `FittedScrollSheetProbe` đo
/// nhầm khung trang ngang của `TabView(.page)` ⇒ số nhớ ≈ chiều cao sheet đang hiện + vùng vạch home ⇒ mỗi lần mở cao thêm
/// ~34 tới toàn màn (kéo tay lên `.large` một lần cũng nhớ toàn màn). Sheet chồng lên sheet khác mà ở nấc toàn màn thì iOS
/// đẩy sheet nghe phía dưới lùi ra sau (thu nhỏ), đóng thì phóng lại ⇒ giật. Đừng thêm `.large` hay quay lại `.fittedSheet`.
///
/// Không observe `TTSManager` (1.3.1053): header tự giữ reader bìa / tên, sheet chỉ giữ mục lục (`TTSChapterListReader`)
/// ⇒ đếm ngược hẹn giờ hay nhịp đọc từng câu không dựng lại danh sách.
struct TTSQuickChapterListSheet: View {
    /// Chạm một chương (TTS đã chuyển chương): sheet nghe đóng sheet này, chờ đóng xong rồi đưa Reader tới chương đó.
    let onOpenChapter: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @StateObject private var chapterReader = TTSChapterListReader()
    @State private var searchQuery = ""
    /// Thứ tự hiện danh sách — mỗi lần mở về tăng dần (mục lục của phiên TTS, không có store sống lâu như Reader).
    @State private var isAscending = true

    /// Nấc duy nhất: bằng nấc đầu của mục lục Reader (`ReaderView.readerChapterListSheet`).
    private static let detentFraction: CGFloat = 0.88
    /// Lề trên header bìa = `ReaderChapterListView.header` (thanh kéo của sheet hệ thống nằm trong khoảng này).
    private static let headerTopPadding: CGFloat = 20

    var body: some View {
        VStack(spacing: 0) {
            TTSQuickChapterListHeader(chapterCount: chapterReader.chapters.count, onOpenReader: {
                dismiss()
                NotificationCenter.default.post(name: NSNotification.Name("openCurrentlyPlayingReader"), object: nil)
            })
            .padding(.top, Self.headerTopPadding)
            searchRow
            TTSQuickChapterList(
                reader: chapterReader,
                searchQuery: searchQuery,
                isAscending: isAscending,
                onSelect: onOpenChapter,
                onClearSearch: { searchQuery = "" }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .presentationDetents([.fraction(Self.detentFraction)])
        .presentationDragIndicator(.visible)
        // Sheet của widget TTS (cửa sổ riêng): gắn lại màu nhấn người dùng chọn cho ô đang chọn / ô tìm.
        .appAccentTint()
    }

    /// Ô tìm + nút đảo ⇅ ở chỗ kính lúp — cùng khuôn `ReaderChapterListView.chapterSearchRow`.
    private var searchRow: some View {
        let count = chapterReader.chapters.count
        return ChapterTOCSearchField(
            text: $searchQuery,
            placeholder: count > 0 ? "Tìm kiếm \(count) chương" : "Tìm kiếm chương",
            palette: .system,
            sortToggle: ChapterTOCSearchField.SortToggle(isAscending: isAscending) { isAscending.toggle() }
        )
        // Ô tìm tự đệm phải 6 (bù lề phải hẹp ở màn khác) — sheet này lề hai bên bằng nhau.
        .padding(.trailing, -6)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }
}
