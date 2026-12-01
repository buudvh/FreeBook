import SwiftUI

/// **Sheet hành động kiểu hub** (anh Bửu duyệt mockup 2026-11-11): cùng kiểu sheet hub / sheet điều khiển nhanh của nhạc,
/// TTS — nền kính tối theo cài đặt ngăn kéo (`DrawerGlassSheetBackground`), bo 16, cao vừa nội dung, vuốt xuống để đóng
/// (không nút chỉ để đóng). Dòng đầu tiêu đề + chú thích; các dòng `HubStyleActionSheetRow`.
///
/// - Dòng thường: chạm ⇒ `close(then: action)` — người trình bày đóng sheet xong mới chạy việc.
/// - Dòng có `page`: chạm ⇒ **chuyển trang ngay trong sheet** (khuôn trang "Tác vụ AI" của sheet hub): sheet lên nấc
///   large (sheet đo trước: `premeasuredSheetActions.setLarge`), header có tiêu đề giữa + nút ‹ (`sheetPageBack`) về
///   trang chính (về lại chiều cao vừa nội dung). Nền danh sách của trang ẩn (`scrollContentBackground(.hidden)`) để thấy
///   kính của sheet.
///
/// Không tự trình bày: dùng `.hubStyleActionSheet(_:)` (`HubStyleActionSheetModifier`) ⇒ sheet nằm trên mọi viên thuốc
/// (`OverlaySheetPresenter`, cửa sổ nhận bàn phím trong lúc có sheet nên trang con có ô nhập được).
struct HubStyleActionSheet: View {
    let content: HubStyleActionSheetContent
    let close: HubStyleActionSheetContent.CloseSheet

    @State private var openPageId: String?
    @Environment(\.premeasuredSheetActions) private var sheetActions

    var body: some View {
        Group {
            if let page = openPage {
                NavigationStack {
                    page.content(close)
                        .scrollContentBackground(.hidden)
                        .pageTitle(page.title, style: .centered) // nút ‹ + tiêu đề: `PageTitleModifier` đọc `sheetPageBack`
                }
                .environment(\.sheetPageBack, {
                    withAnimation(.easeInOut(duration: 0.25)) { openPageId = nil }
                })
                .premeasuredFallbackLargePage()
            } else {
                mainPage
            }
        }
        .environment(\.colorScheme, .dark)
        .appAccentTint()
        .premeasuredFallbackChrome()
        // Sheet đo trước (1.3.1193): trang con ⇒ nấc large, về trang chính ⇒ đo lại rồi về nấc vừa khít.
        .onChange(of: openPageId != nil) { _, isOpen in
            sheetActions.setLarge(isOpen)
        }
    }

    private var openPage: HubStyleActionSheetContent.Page? {
        guard let openPageId else { return nil }
        return content.items.first(where: { $0.id == openPageId })?.page
    }

    private var mainPage: some View {
        VStack(spacing: 8) {
            header
            ForEach(content.items) { item in
                HubStyleActionSheetRow(item: item) { select(item) }
            }
        }
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.top, 26)
        .padding(.bottom, 12)
        // Một nấc cao vừa nội dung: đường chính là sheet **đo trước** của `OverlaySheetPresenter` (1.3.1193) ⇒ trượt lên đúng
        // chiều cao ngay lần đầu; sheet thường của màn (đường lùi) dùng `.fittedSheet` như cũ.
        .premeasuredFallbackFitted("Sheet + · \(content.title)")
    }

    private func select(_ item: HubStyleActionSheetContent.Item) {
        if item.page != nil {
            withAnimation(.easeInOut(duration: 0.25)) { openPageId = item.id }
        } else {
            close(item.action)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(content.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            if let caption = content.caption, !caption.isEmpty {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)
            }
        }
        .padding(.bottom, 2)
    }
}
