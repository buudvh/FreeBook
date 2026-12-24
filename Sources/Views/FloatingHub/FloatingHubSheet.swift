import SwiftUI

/// **Sheet hub** (anh Bửu duyệt mockup 2026-11-11, thay thẻ menu nổi cạnh nút của 1.3.524): chạm nút hub ⇒ sheet cùng kiểu
/// sheet điều khiển nhanh của nhạc / TTS — nền kính tối theo cài đặt **ngăn kéo** (`DrawerGlassSheetBackground`), bo 16,
/// cao vừa nội dung, vuốt xuống để đóng (không nút chỉ để đóng). Trình bày từ **cửa sổ hub** (`FloatingHubSheetHost`) bằng
/// sheet **đo trước** (1.3.1193): thanh kéo, bo, nền, nấc do nơi trình bày lo.
///
/// - Trang chính: dòng đầu "Lối tắt nổi" + "N đang chạy"; **bốn dòng cố định** (AI → Thông báo → Video → Kiểm tra nguồn,
///   `FloatingHubItem.Kind.allCases`) dạng ô bo góc, không vạch ngăn. Dòng không dùng được mờ 40%, không biến mất. Dòng
///   Video giữ ⏸ / ✕ ngay trên dòng (sheet không đóng). Dòng "VPN 1.1.1.1" (1.3.1059–1.3.1258) đã gỡ ở 1.3.1259. Dưới là
///   mục **"Cần xem"** (1.3.1410, `FloatingHubNoticeSection`: bản app mới, truyện mất nguồn, file trình duyệt tải xong — chỉ có mặt khi có tin) rồi
///   mục **"Đang chạy"** (1.3.967,
///   `FloatingHubActivitySection`): mỗi tác vụ nền có tiến độ một ô có thanh, không giới hạn số ô — trang cuộn khi dài.
/// - Trang con trong sheet: "Tác vụ AI" (`FloatingHubAITaskListView`), "Kiểm tra nguồn" khi có hai lượt
///   (`FloatingHubSourceCheckListView`) và "Bản cập nhật mới" (`FloatingHubAppUpdatePage`, 1.3.1410), nút ‹ quay lại;
///   danh sách rỗng / bản mới đã bỏ qua ⇒ tự về trang chính.
/// - **Trang con lớn** (1.3.872, anh Bửu: Thông báo / Kiểm tra nguồn "chuyển giống vậy"): `.notifications`
///   (`NotificationInboxView`) và `.sourceCheck` (màn kiểm tra gắn vào lượt đang thu nhỏ,
///   `MinimizedSourceCheckCoordinator.embeddedScreen`) — sheet lên nấc large, nút ‹ (`sheetPageBack`) về trang chính
///   (về lại chiều cao vừa nội dung). Trước đó hai màn này mở bằng sheet riêng sau khi đóng sheet hub.
/// - Chạm một dòng mở mục ⇒ container đóng sheet **xong** mới mở (`FloatingHubSheetState.dismiss(then:)`).
///
/// Đọc thẳng `FloatingHubPresentationReader` (chỉ sống khi sheet mở nên vẽ lại theo snapshot là chấp nhận được).
struct FloatingHubSheet: View {
    enum Page: Equatable {
        case main
        case aiTasks
        /// Hai lượt kiểm tra nguồn cùng thu nhỏ (1.3.697).
        case sourceChecks
        /// Màn Thông báo ngay trong sheet (1.3.872).
        case notifications
        /// Màn kiểm tra của một lượt ngay trong sheet (1.3.872).
        case sourceCheck(MinimizedSourceCheckCoordinator.EmbeddedPage)
        /// "Bản cập nhật mới" — chạm ô "Có bản mới" ở mục "Cần xem" (1.3.1410, `FloatingHubAppUpdatePage`).
        case appUpdate
        /// "Kết quả chuyển nguồn" — từng truyện mất nguồn vừa chuyển được / lỗi (1.3.1413, `FloatingHubRebindResultsPage`).
        case rebindResults

        /// Trang lớn (nấc large, nội dung tự cuộn) — không đo chiều cao.
        var isFullPage: Bool {
            switch self {
            case .notifications, .sourceCheck: return true
            case .main, .aiTasks, .sourceChecks, .appUpdate, .rebindResults: return false
            }
        }
    }

    /// Lời gọi về container (`FloatingHubContainerViewController+Actions`).
    struct Actions {
        let onSelect: (FloatingHubItem.Kind) -> Void
        let onTogglePlayback: (FloatingHubItem.Kind) -> Void
        let onStopPlayback: (FloatingHubItem.Kind) -> Void
        let onSelectAITask: (String) -> Void
        let onSelectSourceCheck: (MinimizedSourceCheck.Kind) -> Void
        /// Chạm một truyện ở trang Thông báo: đóng sheet rồi mở Reader.
        let onOpenInboxBook: (Book) -> Void
        /// Nút ‹ / ⌄ của trang kiểm tra: giao lượt cho hub rồi về trang chính.
        let onLeaveSourceCheck: (MinimizedSourceCheck.Kind) -> Void
        /// Nút "Lưu" của file tải từ trình duyệt: đóng sheet rồi mở bảng chia sẻ.
        let onShareBrowserDownload: (UUID) -> Void
    }

    @ObservedObject var reader: FloatingHubPresentationReader
    @ObservedObject var state: FloatingHubSheetState
    let actions: Actions
    @Environment(\.premeasuredSheetActions) private var sheetActions

    var body: some View {
        Group {
            if shownPage.isFullPage {
                fullPage
            } else {
                compactPage
            }
        }
        .environment(\.colorScheme, .dark)
        .appAccentTint()
        .animation(.easeInOut(duration: 0.2), value: shownPage)
        // Trang lớn ⇒ nấc large; về trang nhỏ ⇒ sheet đo lại rồi về nấc vừa khít (`PremeasuredSheetController.setLarge`).
        .onChange(of: shownPage.isFullPage) { _, isFull in
            sheetActions.setLarge(isFull)
        }
    }

    /// Trang chính và trang con nhỏ: **không cuộn** — sheet đo trước (1.3.1193, `FloatingHubSheetHost`) đo chiều cao tự
    /// nhiên rồi mới trình bày (trượt lên đúng chiều cao ngay lần đầu; 1.3.1191 dùng `.fittedSheet`, lần đầu trên máy vẫn
    /// đổi nấc sau khi trượt). Mục "Đang chạy" không giới hạn số ô ⇒ cao hơn màn thì nơi trình bày tự bọc `ScrollView`
    /// (`scrollsWhenTall`, 1.3.967 là `ScrollView` ở đây).
    private var compactPage: some View {
        content
            // Lề header chung (1.3.1017): mũi ‹ của trang con, tiêu đề và mép ô thẳng một lề với thanh hệ thống.
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.top, 26)
            .padding(.bottom, 12)
    }

    /// Trang lớn: màn có sẵn trong `NavigationStack` riêng, nền danh sách ẩn để thấy kính của sheet. Cửa sổ hub không có
    /// `modelContainer` ⇒ gắn ở đây (màn Thông báo `@Query` bảng `Book`, thiếu là crash).
    @ViewBuilder
    private var fullPage: some View {
        let page = pageContent
            .scrollContentBackground(.hidden)
        if let container = FloatingHubWindowManager.shared.modelContainer {
            page.modelContainer(container)
        } else {
            page
        }
    }

    @ViewBuilder
    private var pageContent: some View {
        switch shownPage {
        case .notifications:
            // `NotificationInboxView` tự có `NavigationStack`; nút ‹ do `PageTitleModifier` dựng khi có `sheetPageBack`.
            NotificationInboxView(onOpenBook: actions.onOpenInboxBook)
                .environment(\.sheetPageBack, { state.page = .main })
        case .sourceCheck(let embedded):
            let leave = { actions.onLeaveSourceCheck(embedded.kind) }
            NavigationStack {
                // Màn tự đóng (⌄ đã ẩn ⇒ chủ yếu "Mở lượt đang chạy", sau đó `reopen` trình bày từ cửa sổ chính) ⇒ đóng hẳn
                // sheet hub, kẻo màn mở lại nằm dưới sheet.
                // Màn kiểm tra dùng `.pageTitle(…, style: .centered)` ⇒ `PageTitleModifier` dựng nút ‹ từ `sheetPageBack`.
                MinimizedSourceCheckCoordinator.shared.embeddedScreen(embedded, onClose: { state.dismiss() })
            }
            .environment(\.sheetPageBack, leave)
        case .main, .aiTasks, .sourceChecks, .appUpdate, .rebindResults:
            EmptyView()
        }
    }

    /// Trang đang hiện; danh sách của trang con rỗng (AI vừa xong, lượt kiểm tra vừa đóng, bản mới vừa bị bỏ qua) ⇒ trang
    /// chính.
    private var shownPage: Page {
        let snapshot = reader.snapshot
        switch state.page {
        case .aiTasks where snapshot.aiTasks.isEmpty, .sourceChecks where snapshot.sourceChecks.isEmpty,
             .appUpdate where AppUpdateRepository.shared.pendingUpdate == nil,
             .rebindResults where MissingSourceRebindCoordinator.shared.results.isEmpty:
            return .main
        default:
            return state.page
        }
    }

    @ViewBuilder
    private var content: some View {
        let snapshot = reader.snapshot
        switch shownPage {
        case .main:
            VStack(spacing: 8) {
                mainHeader(runningCount: snapshot.runningTaskCount)
                ForEach(FloatingHubItem.Kind.allCases, id: \.self) { kind in
                    FloatingHubMenuRow(
                        item: snapshot.items.first(where: { $0.kind == kind }) ?? FloatingHubItem(kind: kind),
                        onSelect: { selectMainRow(kind) },
                        onTogglePlayback: { actions.onTogglePlayback(kind) },
                        onStop: { actions.onStopPlayback(kind) }
                    )
                }
                // Bản app mới + truyện mất nguồn (1.3.1410, thay hai dải báo của Kệ); chỉ có mặt khi có tin.
                FloatingHubNoticeSection(
                    onOpenUpdate: { state.page = .appUpdate },
                    onOpenRebindResults: { state.page = .rebindResults },
                    onShareDownload: actions.onShareBrowserDownload
                )
                // Tác vụ nền có thanh tiến độ (1.3.967); chạm ⇒ trang Thông báo trong sheet như dòng Thông báo.
                FloatingHubActivitySection(onSelect: { selectMainRow(.notifications) })
            }
        case .aiTasks:
            FloatingHubAITaskListView(
                tasks: snapshot.aiTasks,
                onSelect: actions.onSelectAITask,
                onBack: { state.page = .main }
            )
        case .sourceChecks:
            FloatingHubSourceCheckListView(
                entries: snapshot.sourceChecks,
                onSelect: actions.onSelectSourceCheck,
                onBack: { state.page = .main }
            )
        case .appUpdate:
            if let update = AppUpdateRepository.shared.pendingUpdate {
                FloatingHubAppUpdatePage(update: update, onBack: { state.page = .main })
            }
        case .rebindResults:
            FloatingHubRebindResultsPage(
                results: MissingSourceRebindCoordinator.shared.results,
                onBack: { state.page = .main }
            )
        case .notifications, .sourceCheck:
            EmptyView()
        }
    }

    /// `runningCount` đếm **tác vụ** (`Snapshot.runningTaskCount`, 1.3.967), không đếm loại dòng.
    private func mainHeader(runningCount running: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Lối tắt nổi")
                .font(.headline)
                .foregroundStyle(.primary)
            Spacer(minLength: 8)
            if running > 0 {
                Text("\(running) đang chạy")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 2)
    }

    /// AI ⇒ trang "Tác vụ AI"; Kiểm tra nguồn có hai lượt ⇒ trang chọn lượt; còn lại giao container (đóng sheet rồi mở).
    private func selectMainRow(_ kind: FloatingHubItem.Kind) {
        switch kind {
        case .ai:
            state.page = .aiTasks
        case .sourceCheck where reader.snapshot.sourceChecks.count > 1:
            state.page = .sourceChecks
        default:
            actions.onSelect(kind)
        }
    }
}

extension View {
    /// Một dòng của sheet hub: ô bo góc 12 nền mờ theo màu chữ, không vạch ngăn (kiểu Danh sách của app).
    func hubSheetPanelRow() -> some View {
        padding(.leading, 12)
            .padding(.trailing, 8)
            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
