import SwiftUI

/// **Bộ giữ focus của ô nghĩa** ở màn Sửa từ (1.3.1176, anh Bửu: màn Thêm / Sửa mở từ màn Sửa từ "lần đầu bấm vào ô nhập
/// nghĩa bàn phím hiển lên rồi bị tắt" — bản 1.3.1172 giữ nấc lúc bàn phím hiện ra máy vẫn lỗi).
///
/// Nguyên nhân thật **chưa bắt được** (app chạy qua LiveContainer, không đính debugger; chưa có log phiên lúc lỗi). Các nghi
/// vấn đã xử lý cùng bản: nền nội dung của sheet tự tắt bàn phím mà không lọc chạm vào ô nghĩa (đã bỏ — chạm ngoài ô nhập do
/// bộ chung `KeyboardDismissGesture` lo), sheet bên dưới ghi `@State` và vẽ lại giữa lúc bàn phím của sheet con trượt lên
/// (đã chặn — `ProbeBox.isCovered`). Còn một nghi vấn chưa đụng: thanh công cụ bàn phím tạo lười rồi `reloadInputViews()` ở
/// lần focus đầu (`KeyboardTextToolbarInstaller`). Thay vì đoán tiếp, chữa luôn triệu chứng:
/// - ô nghĩa mất focus **≤ `refocusWindow` giây** sau khi nhận mà **không** do người dùng (chạm ngoài ô nhập, nút đóng bàn
///   phím — `KeyboardDismissGesture.recentUserDismiss`), không chuyển sang ô chữ gốc, sheet không đang đóng (`closeAfterSave`,
///   `ProbeBox.isDismissing` — vuốt xuống, `dismiss()` của nơi bọc), không bị sheet con phủ ⇒ focus lại sau `refocusDelay`
///   giây, tối đa `maxRefocus` lần mỗi lần mở;
/// - chỉ cho màn Sửa từ vừa khít (`usesFittedDetent`: có hàng phụ hoặc chế độ danh sách — luồng lọc name local, danh sách
///   vế trái chữ Hán); từ điển VP / Name giữ nguyên;
/// - log `⌨️ [DictEdit] #mã` lúc mở / đóng sheet và mỗi lần ô nghĩa nhận / mất focus (số ms + lý do) — đọc log phiên là
///   biết lần sau còn lỗi thì do đâu.
extension DictEntryEditSheet {
    /// Trạng thái của bộ giữ focus (một `@State` của sheet).
    struct MeaningFocusGuard {
        /// Mất focus sau chừng này giây kể từ lúc nhận thì không còn là "vừa bấm vào đã tắt".
        static let refocusWindow: TimeInterval = 1.0
        static let refocusDelay: TimeInterval = 0.15
        static let maxRefocus = 2
        /// Lần tắt bàn phím do người dùng trong chừng này giây trước khi mất focus ⇒ coi là người dùng tắt.
        static let userDismissWindow: TimeInterval = 0.5
        static let maxLogLines = 12

        /// Mã ngắn của lần mở — ghép các dòng log của cùng một sheet (hai sheet Sửa từ lồng nhau cùng lúc).
        let tag = String(UUID().uuidString.prefix(4))
        var focusedAt: Date?
        var refocusCount = 0
        var isClosing = false
        var logLines = 0
    }

    /// `onAppear` (chạy lại khi trình duyệt tra cứu đóng) — `isFirst` chỉ lần đầu.
    func focusGuardDidAppear(isFirst: Bool) {
        focusGuard.isClosing = false
        // Hiện lại (sheet / màn phủ lên vừa đóng) — cùng mã `#tag` với lần mở; mã **mới** + "mở sheet" lần nữa mà không có
        // "đóng" của mã cũ ⇒ màn bị dựng lại từ đầu (soi lỗi màn Thêm tiền tố / hậu tố "nháy như tải lại", 1.3.1188).
        guard isFirst else {
            focusLog("hiện lại")
            return
        }
        let kind = listMode != nil ? "danh sách" : (accessoryRows != nil ? "có hàng phụ" : "từ điển")
        focusLog("mở sheet (\(kind) · \(trimmedOriginalKey.isEmpty ? "thêm mới" : trimmedOriginalKey))")
    }

    /// `onDisappear`: sheet đóng hoặc bị màn toàn màn (tra cứu) che.
    func focusGuardDidDisappear() {
        focusGuard.isClosing = true
        focusLog("đóng / bị che")
    }

    func meaningFocusDidChange(_ focused: Bool) {
        if focused {
            focusGuard.focusedAt = Date()
            focusLog("ô nghĩa nhận focus")
            return
        }
        guard let since = focusGuard.focusedAt else { return }
        focusGuard.focusedAt = nil
        let elapsed = Date().timeIntervalSince(since)
        let byUser = KeyboardDismissGesture.shared.recentUserDismiss(within: MeaningFocusGuard.userDismissWindow)
        let isCovered = fitting.probe.isCovered
        let isClosing = focusGuard.isClosing || fitting.probe.isDismissing
        let reason: String
        if isClosing {
            reason = "sheet đang đóng"
        } else if isCovered {
            reason = "có sheet con phủ lên"
        } else if isKeyFieldFocused {
            reason = "chuyển sang ô chữ gốc"
        } else {
            reason = byUser.map { "do \($0)" } ?? "không do người dùng"
        }
        // Mất focus ≤ `refocusWindow` mà không ai tắt = đúng dấu hiệu lỗi ⇒ dòng ❌ (ghi cả khi công tắc log tắt — công tắc tự
        // tắt mỗi lần mở app nên tới 1.3.1181 chưa bắt được dòng nào của lỗi này trên máy).
        let isUnexplained = byUser == nil && !isClosing && !isCovered && !isKeyFieldFocused
            && elapsed <= MeaningFocusGuard.refocusWindow
        focusLog("\(isUnexplained ? "❌ " : "")ô nghĩa mất focus sau \(Int(elapsed * 1000)) ms — \(reason)")
        guard usesFittedDetent, byUser == nil, !isClosing, !isCovered, !isKeyFieldFocused,
              elapsed <= MeaningFocusGuard.refocusWindow,
              focusGuard.refocusCount < MeaningFocusGuard.maxRefocus else { return }
        focusGuard.refocusCount += 1
        focusLog("⇒ tự focus lại ô nghĩa (lần \(focusGuard.refocusCount))")
        DispatchQueue.main.asyncAfter(deadline: .now() + MeaningFocusGuard.refocusDelay) {
            guard !focusGuard.isClosing, !fitting.probe.isDismissing, !isKeyFieldFocused, !fitting.probe.isCovered else {
                return
            }
            isMeaningFocused = true
        }
    }

    /// Màn Thêm của danh sách (ô chữ gốc mở sẵn, 1.3.1180): focus ô chữ gốc khi sheet **mở xong và đã khớp nấc**
    /// (`FittedDetent.finishOpening` ⇒ `ProbeBox.afterOpening`), nấc vừa đổi thì chờ thêm `focusDelayAfterFit`. Trước đó
    /// focus ngay lúc mở ⇒ bàn phím bật giữa lúc sheet còn trượt lên, nấc vừa khít bị giữ (bàn phím đang hiện) ở nấc lúc mở
    /// suốt lúc gõ — lần Thêm đầu của mỗi phiên app đứng ở 420. Sheet đang đóng / bị phủ hay người dùng đã tự chạm ô ⇒ thôi.
    func focusKeyFieldWhenOpened() {
        let focus: () -> Void = {
            guard isEditingKey, !isKeyFieldFocused, !isMeaningFocused, !focusGuard.isClosing,
                  !fitting.probe.isDismissing, !fitting.probe.isCovered else { return }
            focusLog("focus ô chữ gốc (sheet đã mở xong)")
            isKeyFieldFocused = true
        }
        guard usesFittedDetent, fitting.isOpening else {
            DispatchQueue.main.async { focus() }
            return
        }
        fitting.probe.afterOpening = { adjusted in
            DispatchQueue.main.asyncAfter(deadline: .now() + (adjusted ? FittedDetent.focusDelayAfterFit : 0)) { focus() }
        }
    }

    /// Lưu xong ⇒ đóng sheet; đánh dấu đang đóng **trước** để ô nghĩa mất focus lúc đóng không bị focus lại (kể cả khi tắt
    /// "chạm ngoài là tắt bàn phím" — không có lần chạm nào được ghi).
    func closeAfterSave() {
        focusGuard.isClosing = true
        sheetActions.close(fallback: dismiss)
    }

    private func focusLog(_ message: String) {
        guard focusGuard.logLines < MeaningFocusGuard.maxLogLines else { return }
        focusGuard.logLines += 1
        AppLogger.shared.log("⌨️ [DictEdit] #\(focusGuard.tag) " + message)
    }
}
