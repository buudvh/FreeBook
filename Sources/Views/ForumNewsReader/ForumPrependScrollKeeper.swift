import SwiftUI
import UIKit

/// Giữ chỗ đọc đứng yên khi chủ đề diễn đàn **chèn trang trước lên trên** (1.3.1289, anh Bửu: "vẫn còn giật khi cuộn lên
/// đầu"). Gắn làm `.background` của nội dung trong `ScrollView` (`ForumThreadContentView`): view UIKit trong suốt, không
/// nhận chạm, tìm `UIScrollView` cha.
///
/// - `token` (= `ForumThreadSession.prependToken`) đổi **cùng lượt cập nhật** với `items` ⇒ `updateUIView` chạy trước khi
///   UIKit dàn lại nội dung: chụp chiều cao nội dung + offset lúc đó.
/// - Trong `window` giây sau đó, mỗi lần chiều cao nội dung đổi (bài mới chèn lên, LazyVStack đo lại bài vừa chèn ngay trên
///   màn) ⇒ cộng đúng phần chênh vào offset **ngay trong lượt dàn** (KVO `contentSize`) ⇒ không có khung hình nào lộ nội dung
///   bị đẩy xuống, kể cả khi đang trôi quán tính / nảy ở đầu (UIScrollView vẫn trôi tiếp từ offset mới).
/// - SwiftUI tự giữ chỗ rồi (`scrollPosition` — lần đổi đầu tiên sau khi chèn, offset đã nhích ≈ phần chênh) ⇒ cả lượt đó
///   không cộng (khỏi cộng hai lần); xét **một lần** ở lần đổi đầu — các lần sau người đọc đang trôi làm offset nhích, so
///   lại dễ nhầm.
/// - Log `📜 [ForumScroll]` (theo công tắc log): phần chênh, offset trước / sau, hay SwiftUI đã tự giữ — gửi log nếu còn giật.
struct ForumPrependScrollKeeper: UIViewRepresentable {
    let token: Int

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.update(token: token)
    }

    static func dismantleUIView(_ uiView: ProbeView, coordinator: ()) {
        uiView.stop()
    }

    final class ProbeView: UIView {
        private static let window: TimeInterval = 0.8

        private var token: Int?
        private var observation: NSKeyValueObservation?
        private var lastHeight: CGFloat = 0
        private var lastOffsetY: CGFloat = 0
        private var deadline = Date.distantPast
        /// `nil` = chưa xét (lần đổi đầu sau khi chèn).
        private var swiftUIKeepsPosition: Bool?

        func update(token newToken: Int) {
            defer { token = newToken }
            // Lần đầu chỉ ghi nhận token (mở chủ đề không phải lượt chèn).
            guard let token, newToken != token, let scrollView = parentScrollView else { return }
            lastHeight = scrollView.contentSize.height
            lastOffsetY = scrollView.contentOffset.y
            deadline = Date().addingTimeInterval(Self.window)
            swiftUIKeepsPosition = nil
            guard observation == nil else { return }
            observation = scrollView.observe(\.contentSize, options: [.new]) { [weak self] scrollView, _ in
                MainActor.assumeIsolated { self?.contentSizeChanged(scrollView) }
            }
        }

        func stop() {
            observation?.invalidate()
            observation = nil
        }

        private func contentSizeChanged(_ scrollView: UIScrollView) {
            let height = scrollView.contentSize.height
            guard Date() < deadline else {
                lastHeight = height
                return
            }
            let delta = height - lastHeight
            guard abs(delta) > 0.5 else { return }
            let before = scrollView.contentOffset.y
            let moved = before - lastOffsetY
            if swiftUIKeepsPosition == nil {
                swiftUIKeepsPosition = abs(moved - delta) < max(1, abs(delta) * 0.5)
            }
            if swiftUIKeepsPosition == true {
                AppLogger.shared.log("📜 [ForumScroll] Chèn trang trước: cao +\(Int(delta)) pt, SwiftUI đã tự giữ chỗ (offset +\(Int(moved)))")
            } else {
                scrollView.contentOffset.y = before + delta
                AppLogger.shared.log("📜 [ForumScroll] Chèn trang trước: cao +\(Int(delta)) pt, bù offset \(Int(before)) → \(Int(before + delta))")
            }
            lastHeight = height
            lastOffsetY = scrollView.contentOffset.y
        }
    }
}
