import SwiftUI

struct ReaderHeaderFooterOverlayView: View {
    let selectedTheme: ReaderTheme
    @Binding var isTranslationEnabled: Bool
    @Binding var isAutoScrollDisabled: Bool
    @Binding var showingBookDictionary: Bool
    /// Sheet "Lọc name local" (`ReaderView+LocalNameFilter`).
    @Binding var showingLocalNameFilter: Bool
    /// Màn "Name từ tiện ích" (`ReaderView+NameSource`).
    @Binding var showingNameSource: Bool
    @Binding var showingBypassBrowser: Bool
    @Binding var showingSettings: Bool
    @Binding var showingChapterList: Bool
    let readerBookDisplayTitle: String
    let readerChapterDisplayTitle: String
    let bookId: String
    let packageId: String
    let sourceName: String
    let hasLocalBook: Bool
    let isLocalTXTBook: Bool
    let chapterIndex: Int
    let pendingNavigationIndex: Int?
    let navigationFailureMessage: String?
    let totalChaptersCount: Int
    let readerPresentedChapterIndex: Int
    let readerProgressPercent: Double

    let onDismiss: () -> Void
    let onReloadChapter: () -> Void
    let onChangeSource: () -> Void
    let onOpenChapterList: () -> Void
    let onOpenReaderSearch: () -> Void
    let onPrevChapter: () -> Void
    let onNextChapter: () -> Void
    let onOpenAppSettings: () -> Void
    let onOpenAI: () -> Void
    let onOpenRecap: () -> Void
    /// Popup "Chi tiết sách" (1.3.1422).
    let onOpenBookInfo: () -> Void
    /// Dấu trang của chương đang hiện (1.3.1040). `nil` ⇒ không có nút (truyện chưa có trong thư viện).
    var isChapterBookmarked = false
    var onToggleBookmark: (() -> Void)? = nil

    @State private var showingOptionsMenu = false // Ngăn kéo "…"

    var readerChromeBackground: Color {
        selectedTheme.backgroundColor
    }

    var body: some View {
        VStack {
            // Header View
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    // Lưới header chung (1.3.1017): mũi back chung chạm lề; cụm phải giữ cách 6 khung 36 (ngoại lệ của
                    // header Reader), "…" ngoài cùng canh phải để icon chạm lề.
                    HeaderBackButton(tint: selectedTheme.textColor, action: onDismiss)

                    Spacer()

                    HStack(spacing: 6) {
                        // Dấu trang chương đang hiện (1.3.1040): đặc + màu nhấn khi chương đã có dấu.
                        if let onToggleBookmark {
                            Button(action: onToggleBookmark) {
                                Image(systemName: isChapterBookmarked ? "bookmark.fill" : "bookmark")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(isChapterBookmarked ? Color.accentColor : selectedTheme.textColor)
                                    .frame(width: 36, height: 38)
                            }
                            .accessibilityLabel(isChapterBookmarked ? "Bỏ dấu trang chương này" : "Đánh dấu chương này")
                        }

                        // Tìm trong chương — để cạnh nút cuộn theo TTS thay vì nằm trong menu "..."
                        Button(action: onOpenReaderSearch) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(selectedTheme.textColor)
                                .frame(width: 36, height: 38)
                        }
                        .accessibilityLabel("Tìm trong chương")

                        // Nút toggle tự động cuộn theo Highlight TTS - luôn hiển thị
                        Button(action: { isAutoScrollDisabled.toggle() }) {
                            Image(systemName: isAutoScrollDisabled ? "scroll" : "scroll.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(isAutoScrollDisabled ? selectedTheme.textColor.opacity(0.85) : .white)
                                .frame(width: 34, height: 34)
                                .background(selectedTheme.textColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
                                .frame(width: 36, height: 38)
                        }
                        .accessibilityLabel(isAutoScrollDisabled ? "Bật cuộn theo Highlight TTS" : "Tắt cuộn theo Highlight TTS")

                        if !isLocalTXTBook {
                            Button(action: onReloadChapter) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(selectedTheme.textColor)
                                    .frame(width: 36, height: 38)
                            }
                            .accessibilityLabel("Tải lại chương")
                        }

                        Button(action: onOpenAI) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(selectedTheme.textColor)
                                .frame(width: 36, height: 38)
                        }
                        .accessibilityLabel("Trợ lý AI")

                        Button(action: { showingSettings = true }) {
                            Image(systemName: "gearshape")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(selectedTheme.textColor)
                                .frame(width: 36, height: 38)
                        }
                        .accessibilityLabel("Cài đặt trình đọc")

                        Button(action: { showingOptionsMenu = true }) {
                            Image(systemName: "ellipsis.circle")
                                .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                                .foregroundColor(selectedTheme.textColor)
                                .frame(
                                    width: HeaderMetrics.iconFrameWidth,
                                    height: HeaderMetrics.iconFrameHeight,
                                    alignment: .trailing
                                )
                        }
                        .accessibilityLabel("Tùy chọn trình đọc")
                    }
                }

                HStack(alignment: .center, spacing: 8) {
                    ReaderTranslationScopeMenuView(
                        bookId: bookId,
                        packageId: packageId,
                        sourceName: sourceName,
                        textColor: selectedTheme.textColor,
                        showBackground: true,
                        iconSize: HeaderMetrics.assetIconSize,
                        // Chương đang hiện (cùng chỉ số với tên chương bên cạnh) ⇒ chấm cam + hàng báo "QT thay thế".
                        chapterIndex: readerPresentedChapterIndex
                    )

                    // Cỡ chữ như `HeaderTitleBlock` (dòng 1 tên truyện, dòng 2 chương màu phụ); không dùng thẳng khối đó
                    // vì dòng chương có mũi ⌄ đi kèm.
                    Button(action: onOpenChapterList) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(readerBookDisplayTitle)
                                .font(.system(size: HeaderMetrics.infoTitleFontSize, weight: .semibold))
                                .foregroundColor(selectedTheme.textColor)
                                .lineLimit(1)
                                .truncationMode(.tail)

                            HStack(spacing: 6) {
                                Text(readerChapterDisplayTitle)
                                    .font(.system(size: HeaderMetrics.infoSubtitleFontSize))
                                    .foregroundColor(selectedTheme.textColor.opacity(0.72))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                Image(systemName: "chevron.down")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(selectedTheme.textColor.opacity(0.72))
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Mở danh sách chương, \(readerChapterDisplayTitle)")
                }
            }
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.top, 6)
            .padding(.bottom, 4)
            .background(readerChromeBackground.ignoresSafeArea(edges: .top))

            Spacer()

            // Footer View
            HStack(spacing: 0) {
                Button(action: {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onPrevChapter()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .padding(.leading, 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ReaderNavPressButtonStyle(highlightColor: selectedTheme.textColor))
                .disabled((pendingNavigationIndex ?? chapterIndex) <= 0)
                .opacity((pendingNavigationIndex ?? chapterIndex) <= 0 ? 0.35 : 1.0)

                VStack(spacing: 2) {
                    if let target = pendingNavigationIndex, navigationFailureMessage == nil {
                        HStack(spacing: 4) {
                            ProgressView().controlSize(.small).tint(selectedTheme.textColor)
                            Text("Chương \(target + 1)")
                        }
                    } else {
                        Text(totalChaptersCount > 0 ? "\(readerPresentedChapterIndex + 1)/\(totalChaptersCount)" : "0/0")
                    }
                    Text(String(format: "%.1f%%", readerProgressPercent))
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(selectedTheme.textColor.opacity(0.68))
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(selectedTheme.textColor)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .allowsHitTesting(false)

                Button(action: {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onNextChapter()
                }) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .padding(.trailing, 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ReaderNavPressButtonStyle(highlightColor: selectedTheme.textColor))
                .disabled((pendingNavigationIndex ?? chapterIndex) >= totalChaptersCount - 1)
                .opacity((pendingNavigationIndex ?? chapterIndex) >= totalChaptersCount - 1 ? 0.35 : 1.0)
            }
            .foregroundColor(selectedTheme.textColor)
            .frame(height: 52)
            .background(readerChromeBackground.ignoresSafeArea(edges: .bottom))
        }
        // Ngăn kéo luôn tông tối riêng, đọc rõ với mọi theme của Reader. Ngăn kéo ở cửa sổ riêng nên "Mở Cài đặt" đóng
        // cả Reader ngay lúc ngăn kéo bắt đầu trượt ra; màn rời đi thì ngăn kéo vẫn trượt nốt rồi ẩn.
        .sideDrawerMenu(isPresented: $showingOptionsMenu, title: "Tuỳ chọn trình đọc") {
            if hasLocalBook {
                SideDrawerActionRow("Chi tiết sách", systemImage: "info.circle", action: onOpenBookInfo)
            }
            SideDrawerActionRow("Trợ lý AI", systemImage: "sparkles", action: onOpenAI)
            if hasLocalBook {
                SideDrawerActionRow("Trước đó có gì?", systemImage: "text.append", action: onOpenRecap)
                SideDrawerActionRow("Từ điển truyện", systemImage: "book.closed") { showingBookDictionary = true }
                SideDrawerActionRow("Lọc name local", systemImage: "tag") { showingLocalNameFilter = true }
                SideDrawerActionRow("Name từ tiện ích", systemImage: "puzzlepiece.extension") { showingNameSource = true }
            }
            SideDrawerActionRow("Mở bằng trình duyệt", systemImage: "safari") { showingBypassBrowser = true }
            if !isLocalTXTBook {
                SideDrawerActionRow("Đổi nguồn truyện", systemImage: "arrow.triangle.2.circlepath", action: onChangeSource)
            }
            SideDrawerActionRow("Mở Cài đặt", systemImage: "gearshape.fill", action: onOpenAppSettings)
        }
    }

    private struct ReaderNavPressButtonStyle: ButtonStyle {
        let highlightColor: Color

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .background(configuration.isPressed ? highlightColor.opacity(0.12) : Color.clear)
                .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
                .opacity(configuration.isPressed ? 0.7 : 1.0)
                .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
        }
    }
}
