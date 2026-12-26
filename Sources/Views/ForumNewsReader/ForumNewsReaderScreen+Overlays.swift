import SwiftUI

/// Ngăn kéo ⋯, sheet và màn phủ của màn đọc diễn đàn / tin tức: Danh sách trang (chủ đề — nấc 0,88; chạm trang đã tải ⇒
/// cuộn tới, chưa tải ⇒ dựng lại dãy từ trang đó), Cài đặt trình đọc (`ReaderSettingsView`, ẩn hai công tắc
/// tên chương), Từ điển truyện (toàn màn như Reader — chỉ khi đã có sách), trình xem ảnh,
/// trình phát video / âm thanh, Tất cả bình luận (bài báo), trình duyệt (link trong bài, "Mở bằng trình duyệt", "Mở link
/// lỗi").
extension ForumNewsReaderScreen {
    func withOverlays<Content: View>(_ content: Content) -> some View {
        content
            .sideDrawerMenu(isPresented: $showingMenu, title: request.kind == .news ? "Bài báo" : "Chủ đề") {
                if let thread {
                    SideDrawerActionRow("Danh sách trang", systemImage: "list.bullet") { showingPageList = true }
                    SideDrawerToggleRow("Chỉ xem chủ thớt", systemImage: "person.fill.checkmark", isOn: Binding(
                        get: { thread.showsOnlyOP },
                        set: { thread.setShowsOnlyOP($0) }
                    ))
                }
                SideDrawerActionRow("Cài đặt trình đọc", systemImage: "textformat.size") { showingSettings = true }
                if bookExists {
                    SideDrawerActionRow("Từ điển truyện", systemImage: "book.closed") { showingDictionary = true }
                }
                SideDrawerActionRow("Mở bằng trình duyệt", systemImage: "safari") { openURL(request.detailUrl) }
            }
            .sheet(isPresented: $showingSettings, onDismiss: syncTranslation) {
                ReaderSettingsView(
                    bookId: bookId,
                    fontSize: $fontSize,
                    lineSpacing: $lineSpacing,
                    fontFamily: $fontFamily,
                    selectedTheme: $theme,
                    isTranslationEnabled: $isTranslationEnabled,
                    showChapterTitle: .constant(false),
                    removeDuplicatedTitle: .constant(false),
                    packageId: request.packageId,
                    sourceName: request.sourceName,
                    showsChapterTitleOptions: false,
                    ruleSheet: $settingsRuleSheet,
                    onShowChapterTitleChanged: { _ in },
                    onRemoveDuplicatedTitleChanged: { _ in }
                )
            }
            .fullScreenCover(isPresented: $showingDictionary, onDismiss: syncTranslation) {
                NavigationStack {
                    BookDictionaryView(bookId: bookId, bookName: request.title ?? "", isPresentedAsSheet: true)
                }
                .opaqueScreenBackground()
            }
            // Panel Dịch của vùng bôi đen (1.3.1286) — đóng ⇒ đồng bộ dịch lại bài.
            .sheet(item: $definitionRequest, onDismiss: syncTranslation) { request in
                ComicDefinitionSheet(request: request)
            }
            .sheet(isPresented: $showingPageList) {
                if let thread {
                    ForumPageListSheet(session: thread, theme: theme) { index in
                        showingPageList = false
                        thread.jump(toPage: index)
                    }
                    .presentationDetents([.fraction(0.88)])
                    .presentationDragIndicator(.visible)
                }
            }
            .fullScreenCover(item: $imageTarget) { gallery in
                RichImageViewer(gallery: gallery) { imageTarget = nil }
            }
            .fullScreenCover(item: $mediaTarget) { target in
                ZStack(alignment: .topLeading) {
                    Color.black.ignoresSafeArea()
                    RichMediaPlayerView(url: target.url, headers: target.headers)
                        .ignoresSafeArea()
                    Button { mediaTarget = nil } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: HeaderMetrics.iconFontSize, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 38, height: 38)
                            .background(Color.white.opacity(0.18), in: Circle())
                    }
                    .padding(16)
                    .accessibilityLabel("Đóng trình phát")
                }
            }
            .sheet(item: $commentsTarget) { target in
                commentsSheet(target.comment)
            }
            .sourcePageBrowser(link: $browserLink, packageId: request.packageId)
            .errorLinkBrowser(link: $errorLink, packageId: request.packageId) {
                thread?.retry()
                news?.start()
            }
    }

    @ViewBuilder
    private func commentsSheet(_ comment: NewsArticle.Comment) -> some View {
        let ext = ExtensionLibraryRepository.snapshot(packageId: request.packageId)
        Group {
            NavigationStack {
                AllCommentsView(
                    category: CategoryResult(title: comment.title, input: comment.input, script: comment.script),
                    localPath: ext?.localPath ?? "",
                    downloadUrl: ext?.downloadUrl ?? "",
                    configJson: ext?.configJson ?? "{}",
                    chineseText: BookDetailText(options: translator?.metaOptions ?? .passthrough, store: translator?.meta),
                    host: request.host,
                    extensionPackageId: request.packageId
                )
            }
            .presentationDragIndicator(.visible)
        }
        .appGlassSheet()
    }
}
