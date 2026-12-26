import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Đặt trong `.background` của màn đọc: báo `ReadingStatsTracker` lúc màn vào / rời cửa sổ và mỗi lần người dùng chạm.
///
/// Dùng cửa sổ của UIKit thay cho `onAppear` / `onDisappear`: cover che màn hay trang khác đẩy lên thì màn đọc rời cửa sổ
/// và ngừng đếm ngay, quay lại thì tự đếm tiếp. Bộ dò chạm không giữ, không chặn cử chỉ nào.
struct ReadingStatsProbe: UIViewRepresentable {
    let bookId: String
    let title: String
    let coverUrl: String
    let packageId: String

    init(bookId: String, title: String, coverUrl: String, packageId: String) {
        self.bookId = bookId
        self.title = title
        self.coverUrl = coverUrl
        self.packageId = packageId
    }

    init(launch: BookContentLaunch, book: Book?) {
        self.init(
            bookId: launch.bookId, title: book?.title ?? launch.bookTitle ?? "",
            coverUrl: book?.coverUrl ?? launch.bookCoverUrl ?? "",
            packageId: book?.extensionPackageId ?? launch.extensionPackageId
        )
    }

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.update(bookId: bookId, info: ReadingStatsMonth.BookInfo(title: title, coverUrl: coverUrl, packageId: packageId))
    }

    static func dismantleUIView(_ view: ProbeView, coordinator: ()) {
        view.stop()
    }

    final class ProbeView: UIView {
        private var bookId = ""
        private var info = ReadingStatsMonth.BookInfo(title: "", coverUrl: "", packageId: "")
        private var recognizer: TouchObserver?

        func update(bookId: String, info: ReadingStatsMonth.BookInfo) {
            guard self.bookId != bookId || self.info != info else { return }
            self.bookId = bookId
            self.info = info
            if window != nil { begin() }
        }

        func stop() {
            if let recognizer { recognizer.view?.removeGestureRecognizer(recognizer) }
            recognizer = nil
            ReadingStatsTracker.shared.endReading(token: ObjectIdentifier(self))
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            stop()
            guard let window else { return }
            let observer = TouchObserver()
            observer.cancelsTouchesInView = false
            observer.delaysTouchesBegan = false
            observer.delaysTouchesEnded = false
            window.addGestureRecognizer(observer)
            recognizer = observer
            begin()
        }

        private func begin() {
            ReadingStatsTracker.shared.beginReading(token: ObjectIdentifier(self), bookId: bookId, info: info)
        }
    }

    /// Chỉ ghi nhận có ngón tay chạm rồi tự bỏ cuộc, nên không bao giờ giành cử chỉ của view nào.
    final class TouchObserver: UIGestureRecognizer {
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            ReadingStatsTracker.shared.noteActivity()
            state = .failed
        }
    }
}
