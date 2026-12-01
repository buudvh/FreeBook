import UIKit

/// Bấm ra ngoài ô nhập là tắt bàn phím — cài **một lần cho toàn app** ở tầng `UIWindow`.
///
/// SwiftUI không có công tắc nào làm việc này: `.scrollDismissesKeyboard` chỉ phản ứng khi *kéo*
/// danh sách, còn gắn `.onTapGesture` vào từng màn thì phải sửa hàng chục view và sẽ ăn mất touch
/// của nút bên dưới. Vì vậy đặt một `UITapGestureRecognizer` lên chính window:
///
/// - `cancelsTouchesInView = false` để nút/hàng danh sách bên dưới vẫn nhận touch như thường —
///   một tap vừa bấm được nút vừa tắt bàn phím.
/// - `shouldRecognizeSimultaneouslyWith` trả `true`, nếu không recognizer này sẽ chặn pan của
///   scroll view và tap chọn hàng của `List`.
/// - `shouldReceive touch` bỏ qua touch rơi vào chính ô nhập (kể cả subview như nút clear của
///   `UITextField`), nếu không bấm vào ô đang gõ lại tự tắt bàn phím.
///
/// Chỉ cài lên window ở level `.normal` (mirror cách lọc của `VisibleBrowserTabManager`): window của
/// TTS widget, nút hub nổi và toast nằm ở level quanh `.alert` và hit-test passthrough, còn
/// bàn phím sống trong window hệ thống riêng nên tap vào bàn phím không bao giờ chạm recognizer này.
///
/// Cài trễ theo `keyboardWillShowNotification` thay vì lúc khởi động: lúc `App.init` chưa có window
/// nào, và cách này phủ luôn window sinh ra sau (scene mới, LiveContainer). Bàn phím tắt thì **gỡ
/// recognizer** theo `keyboardWillHideNotification`: nó chỉ tồn tại đúng quãng có bàn phím để tắt.
///
/// Vì sao phải gỡ chứ không để nằm sẵn cho gọn: `handleTap` gọi `endEditing(true)`, mà lệnh đó buộc
/// **first responder bất kỳ** trong window resign — kể cả `ReaderUITextView` chỉ đọc đang giữ vùng
/// bôi đen, hay `WKContentView` của trang web đang bôi đen chữ. Resign là mất vùng chọn. Recognizer
/// đặt `cancelsTouchesInView = false` và nhận diện đồng thời nên nó không chặn cú long-press chọn
/// chữ; nó chỉ âm thầm xoá vùng chọn ở đúng nhịp thả ngón tay. Vùng bôi **ngắn** trúng nhiều nhất vì
/// tap chỉ fail khi ngón di chuyển quá ngưỡng — kéo một vệt dài thì tap tự fail, chọn một từ thì
/// không. Đây là bug đã xác nhận trên máy thật ở Reader và ở web view tra cứu của công cụ tìm kiếm.
///
/// Người dùng tắt được hành vi này (`KeyboardDismissPreference`, "Không tắt bàn phím"): khi đó recognizer không
/// được cài, bàn phím chỉ tắt bằng nút đóng ở thanh công cụ trên bàn phím (hoặc Return / kéo danh sách).
@MainActor
final class KeyboardDismissGesture: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardDismissGesture()

    /// Đánh dấu recognizer của mình để không cài trùng lên cùng một window.
    private static let gestureName = "TangCongCacKeyboardDismissTap"

    private var isObserving = false
    /// Theo `keyboardWillShow/WillHide` — để `applyPreference()` biết có nên cài recognizer ngay hay chờ lần sau.
    private var isKeyboardVisible = false
    /// Lần tắt bàn phím gần nhất **do người dùng** (chạm ngoài ô nhập ở đây, nút đóng bàn phím của thanh công cụ) — bộ giữ
    /// focus của màn Sửa từ (`DictEntryEditSheet+FocusGuard`, 1.3.1176) dùng để không focus lại khi chính người dùng tắt.
    private var lastUserDismiss: (date: Date, source: String)?
    /// Lớp view của cú chạm gần nhất recognizer nhận (ghi kèm lần tắt bàn phím).
    private var lastTouchedClass = ""

    private override init() {
        super.init()
    }

    /// Gọi một lần khi root view xuất hiện; các lần sau là no-op.
    func activate() {
        guard !isObserving else { return }
        isObserving = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillShow),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillHide),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func keyboardWillShow() {
        isKeyboardVisible = true
        guard KeyboardDismissPreference.tapOutsideDismisses else { return }
        installIfNeeded()
    }

    /// Đổi tuỳ chọn lúc bàn phím **đang mở** (giữ nút đóng bàn phím ⇒ menu): áp dụng ngay, không chờ lần mở sau.
    /// Bàn phím đang tắt thì `uninstall()` là no-op, còn lần `keyboardWillShow` sau tự đọc tuỳ chọn mới.
    func applyPreference() {
        if KeyboardDismissPreference.tapOutsideDismisses {
            if isKeyboardVisible {
                installIfNeeded()
            }
        } else {
            uninstall()
        }
    }

    @objc private func keyboardWillHide() {
        isKeyboardVisible = false
        uninstall()
    }

    private func installIfNeeded() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            for window in scene.windows where window.windowLevel == .normal && !window.isHidden {
                let alreadyInstalled = window.gestureRecognizers?.contains {
                    $0.name == Self.gestureName
                } ?? false
                guard !alreadyInstalled else { continue }

                let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
                tap.name = Self.gestureName
                tap.cancelsTouchesInView = false
                tap.delaysTouchesBegan = false
                tap.delaysTouchesEnded = false
                tap.delegate = self
                window.addGestureRecognizer(tap)
            }
        }
    }

    /// Tắt bàn phím sau **một nhịp**, trừ khi cú chạm vừa rồi đưa focus vào một ô nhập nằm dưới ngón tay (1.3.1181).
    ///
    /// Lỗi đã thấy (anh Bửu: "nhấn vào ô nhập của thêm tiền tố hậu tố bàn phím tự mở rồi đóng"): bàn phím đang mở cho ô chữ
    /// gốc của màn Thêm, chạm vào **vùng** ô nghĩa nhưng không trúng view nhập của UIKit (chữ gợi ý / lề quanh ô do SwiftUI vẽ
    /// — `shouldReceive` leo cây cha không gặp ô nhập) ⇒ ô nghĩa nhận focus, rồi recognizer này `endEditing` ⇒ bàn phím đóng;
    /// lần tắt đó còn bị ghi là "do người dùng" nên bộ giữ focus của màn Sửa từ không focus lại. Thứ tự hai việc trong cùng
    /// một cú chạm không cố định ⇒ chờ một nhịp rồi xét first responder.
    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        guard let window = gesture.view else { return }
        let location = gesture.location(in: window)
        let touchedClass = lastTouchedClass
        DispatchQueue.main.async { [weak self, weak window] in
            MainActor.assumeIsolated {
                guard let self, let window else { return }
                self.finishTap(in: window, at: location, touchedClass: touchedClass)
            }
        }
    }

    private func finishTap(in window: UIView, at location: CGPoint, touchedClass: String) {
        if let input = Self.currentFirstResponder() as? UIView, input.window === window, isEditableTextInput(input),
           input.convert(input.bounds, to: window).insetBy(dx: -12, dy: -12).contains(location) {
            AppLogger.shared.log("⌨️ [KeyboardDismiss] Không tắt bàn phím: chạm vào vùng ô nhập vừa nhận focus "
                + "(\(NSStringFromClass(type(of: input))), chạm \(touchedClass))")
            return
        }
        noteUserDismiss("chạm ngoài ô nhập (\(touchedClass))")
        window.endEditing(true)
    }

    /// Giữ tạm kết quả của `currentFirstResponder()`.
    fileprivate static weak var capturedFirstResponder: UIResponder?

    /// First responder hiện tại của app (gửi action tới `nil` ⇒ UIKit giao cho first responder); `nil` khi không có.
    static func currentFirstResponder() -> UIResponder? {
        capturedFirstResponder = nil
        UIApplication.shared.sendAction(#selector(UIResponder.tcc_captureFirstResponder(_:)), to: nil, from: nil, for: nil)
        defer { capturedFirstResponder = nil }
        return capturedFirstResponder
    }

    /// Ghi một lần tắt bàn phím do người dùng (`source` để log).
    func noteUserDismiss(_ source: String) {
        lastUserDismiss = (Date(), source)
    }

    /// Nguồn của lần tắt bàn phím do người dùng trong `interval` giây vừa qua; `nil` = không có.
    func recentUserDismiss(within interval: TimeInterval) -> String? {
        guard let last = lastUserDismiss, Date().timeIntervalSince(last.date) <= interval else { return nil }
        return last.source
    }

    /// Gỡ recognizer khỏi **mọi** window, không lọc theo level hay `isHidden` như lúc cài: window có
    /// thể đã bị ẩn giữa hai lần bàn phím, mà recognizer bỏ sót thì vẫn bắn `endEditing` lúc thả tay.
    ///
    /// Gỡ giữa lúc một cú chạm đang diễn ra là an toàn: UIKit huỷ recognizer đó nên không action nào
    /// nổ nữa. Đúng thứ cần cho luồng "bàn phím đang mở rồi long-press bôi đen chữ trong Reader" —
    /// `UITextView` giành first responder ⇒ bàn phím tắt ⇒ recognizer biến mất **trước** nhịp thả tay.
    private func uninstall() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            for window in scene.windows {
                guard let recognizers = window.gestureRecognizers else { continue }
                for recognizer in recognizers where recognizer.name == Self.gestureName {
                    window.removeGestureRecognizer(recognizer)
                }
            }
        }
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard let touched = touch.view else { return true }
        lastTouchedClass = NSStringFromClass(type(of: touched))
        return !isEditableTextInput(touched)
    }

    /// Leo ngược cây view: touch thật sự thường nằm ở subview của ô nhập, không phải ô nhập.
    ///
    /// Chỉ tính ô **đang nhập được** — `ReaderUITextView` là `UITextView` chỉ đọc nên tap vào chữ
    /// trong trình đọc vẫn tắt được bàn phím.
    private func isEditableTextInput(_ view: UIView) -> Bool {
        var node: UIView? = view
        while let current = node {
            if let field = current as? UITextField {
                return field.isEnabled
            }
            if let textView = current as? UITextView {
                return textView.isEditable
            }
            if current is UISearchBar {
                return true
            }
            node = current.superview
        }
        return false
    }
}

extension UIResponder {
    /// Đích của `KeyboardDismissGesture.currentFirstResponder()`.
    @objc fileprivate func tcc_captureFirstResponder(_ sender: Any?) {
        KeyboardDismissGesture.capturedFirstResponder = self
    }
}
