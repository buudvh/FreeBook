import SwiftUI

/// Công cụ dịch của màn đọc truyện tranh, như Reader:
/// - Ngăn kéo `⋯` (1.3.833) mở **Cài đặt dịch** (`ComicTranslationSettingsSheet`) và **Từ điển truyện** (`BookDictionaryView`
///   dạng sheet — chỉ khi truyện đã có `Book` trên máy, Reader cũng vậy).
/// - **Dịch** (1.3.837): chạm một khối dịch trên trang ⇒ `definitionRequest` ⇒ `ComicDefinitionSheet`.
/// - **Chi tiết sách** (1.3.1422): hàng đầu ngăn kéo, khi truyện đã có `Book`; `toolCoversReader` báo trình duyệt / popup
///   đổi bìa mở từ đó, hoặc Từ điển truyện (toàn màn), đang che màn đọc ⇒ màn đọc không dọn dẹp ở `onDisappear`.
/// Sheet nào đóng cũng gọi `onToolClosed` để màn dịch lại tên chương + ảnh.
///
/// Tách khỏi `ComicReaderView` để file đó dưới 400 dòng: trạng thái các sheet sống ở đây (trừ hai binding màn đọc cần bật),
/// ngăn kéo do nút `⋯` của thanh trên bật qua `isMenuPresented`. Ngăn kéo chỉ có thông tin truyện và mục dịch — không có gì đổi chương (ngăn kéo
/// đổi chương cũ đã bỏ ở 1.3.667).
struct ComicTranslationToolsModifier: ViewModifier {
    @Binding var isMenuPresented: Bool
    @Binding var definitionRequest: ComicDefinitionSheet.Request?
    @Binding var toolCoversReader: Bool
    let bookId: String
    let packageId: String
    let sourceName: String
    let isChineseSourceHint: Bool?
    let bookTitle: String
    let localBook: Book?
    let chapterIndex: Int
    let isTranslationEnabled: Bool
    let onToolClosed: () -> Void

    @State private var showsSettings = false
    @State private var settingsRuleSheet: ReaderBookRuleSheet?
    @State private var showsDictionary = false
    @State private var bookInfoRequest: BookInfoSheetRequest?

    func body(content: Content) -> some View {
        content
            .sideDrawerMenu(isPresented: $isMenuPresented, title: "Tuỳ chọn truyện tranh") {
                if let localBook {
                    SideDrawerActionRow("Chi tiết sách", systemImage: "info.circle") {
                        bookInfoRequest = BookInfoSheetRequest(book: localBook, openChapterIndex: chapterIndex)
                    }
                }
                SideDrawerActionRow(
                    "Cài đặt dịch",
                    glyph: .translate,
                    detail: isTranslationEnabled ? "Đang bật" : "Đang tắt"
                ) {
                    showsSettings = true
                }
                if localBook != nil {
                    SideDrawerActionRow("Từ điển truyện", systemImage: "book.closed") {
                        toolCoversReader = true
                        showsDictionary = true
                    }
                }
            }
            .bookInfoSheet(item: $bookInfoRequest, coversScreen: $toolCoversReader)
            .sheet(item: $definitionRequest, onDismiss: onToolClosed) { request in
                ComicDefinitionSheet(request: request)
            }
            .sheet(isPresented: $showsSettings, onDismiss: onToolClosed) {
                ComicTranslationSettingsSheet(
                    bookId: bookId,
                    packageId: packageId,
                    sourceName: sourceName,
                    isChineseSourceHint: isChineseSourceHint,
                    ruleSheet: $settingsRuleSheet
                )
            }
            // Toàn màn (1.3.1188, như Reader): đóng bằng ⌄ của `DictionaryHubView`.
            .fullScreenCover(isPresented: $showsDictionary, onDismiss: { toolCoversReader = false }) {
                NavigationStack {
                    BookDictionaryView(bookId: bookId, bookName: bookTitle, isPresentedAsSheet: true)
                }
                .opaqueScreenBackground()
                .preferredColorScheme(.dark)
            }
    }
}
