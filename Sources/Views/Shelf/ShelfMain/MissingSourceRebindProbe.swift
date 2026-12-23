import SwiftUI

/// Dò truyện mất nguồn ở trang gốc Kệ — xem `MissingSourceRebindCoordinator`. Không vẽ gì: truyện chờ hỏi nằm ở
/// `MissingSourceRebindCoordinator.pending`, hiện thành ô ở mục "Cần xem" của sheet hub (`FloatingHubNoticeSection`,
/// 1.3.1410 — anh Bửu: "đem chúng vào sheet hub"; trước đó là dải báo `MissingSourceRebindBanner` ở Kệ).
///
/// Dò mỗi lần trang gốc Kệ hiện (`onAppear`: mở app, quay lại từ Chi tiết, đóng Reader, đổi tab), lúc không màn
/// Chi tiết/Reader nào của Kệ đang mở. Theo Cài đặt › Thư Viện › Truyện mất nguồn:
/// - Hỏi một chạm: mọi truyện tìm thấy vào `pending`, bấm "Chuyển" ở hub là chạy cho tất cả.
/// - Tự chuyển: chạy ngầm cho truyện chỉ khớp một nguồn; truyện khớp từ 2 nguồn vẫn vào `pending` để hỏi.
///
/// Lượt tự chuyển là `Task` không gắn vòng đời view nên vẫn báo toast khi đã rời Kệ, nhưng rời trang gốc Kệ thì coordinator
/// dừng trước khi ghi truyện kế tiếp; truyện đang mở màn của nó thì bỏ qua. Lần hiện Kệ sau thử lại phần còn lại.
struct MissingSourceRebindProbe: View {
    let books: [Book]

    @Environment(\.modelContext) private var modelContext
    @AppStorage(MissingSourceRebindMode.defaultsKey) private var mode: MissingSourceRebindMode = .ask

    private var coordinator: MissingSourceRebindCoordinator { .shared }

    var body: some View {
        // Neo `onAppear`: cần một view thật để nhận sự kiện.
        Color.clear
            .frame(height: 0)
            .accessibilityHidden(true)
            .onAppear {
                coordinator.isShelfRootVisible = true
                refresh()
            }
            // Rời trang gốc Kệ (mở Chi tiết/Reader, đổi tab) ⇒ lượt tự chuyển dừng trước khi ghi truyện kế tiếp.
            .onDisappear { coordinator.isShelfRootVisible = false }
    }

    private func refresh() {
        guard !coordinator.isRunning else { return }
        let found = coordinator.candidates(from: books)
        guard mode == .auto else {
            coordinator.pending = found
            return
        }
        coordinator.pending = found.filter { $0.packageIds.count > 1 }
        let single = found.filter { $0.packageIds.count == 1 }
        guard !single.isEmpty else { return }
        MissingSourceRebindRunner.start(single, isInteractive: false, requiresShelfRoot: true, context: modelContext)
    }
}
