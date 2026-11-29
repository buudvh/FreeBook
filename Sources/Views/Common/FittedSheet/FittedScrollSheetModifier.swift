import SwiftUI
import UIKit

/// Sheet ngắn dựng bằng **`Form` / `List` / `ScrollView`** mở ở nấc **cao đúng nội dung** + `.large` (1.3.1170, anh Bửu:
/// "Dò lại các sheet khác trong app xem cái nào cần sửa lại k" — sau khi xác nhận cách đo của màn Sửa từ ở 1.3.1169).
/// `Form` / `List` là bảng UIKit nên `GeometryReader` không đo được chiều cao tự nhiên ⇒ đầu dò UIKit
/// (`FittedScrollSheetProbe`) đọc `contentSize` của khung cuộn chính + phần ngoài khung (thanh tiêu đề, lề an toàn).
///
/// Luật giống bộ đo của màn Sửa từ (`ui-conventions.md` › "Sheet cao vừa nội dung"):
/// - bỏ số đo lúc khung còn hẹp; theo nội dung **cả hai chiều** (cao lên nâng, thấp đi ≥ 8pt thì hạ);
/// - **không đổi nấc lúc sheet còn đang trượt lên** (1.3.1174, như 1.3.1171 của màn Sửa từ — đổi giữa chừng có thể làm sheet
///   lồng tự đóng): số đo trong lúc trình bày chỉ ghi lại, áp một lần khi sheet trình bày xong (`FittedSheetOpeningProbe`,
///   dự phòng `openingFallback` giây sau `onAppear`);
/// - **giữ nấc suốt lúc bàn phím hiện** (như 1.3.1172): số đo chỉ ghi lại, bàn phím ẩn mới áp;
/// - nấc lúc mở = nấc vừa khít lần trước của **cùng sheet** (`label`) trong phiên app ⇒ từ lần mở thứ hai thường không phải
///   đổi nấc, không giật; lần đầu dùng nấc cũ của sheet (`fallback`). Chưa đo được ⇒ giữ nguyên nên không tệ hơn trước.
/// Người dùng kéo nấc khác thì không bị kéo về.
///
/// Gắn **trên `Form` / `ScrollView`** (bên trong `NavigationStack` nếu có — đầu dò phải nằm cùng bộ điều khiển với khung
/// cuộn), thay cho `.presentationDetents` cũ của sheet.
struct FittedScrollSheetModifier: ViewModifier {
    /// Tên sheet trong dòng log `📐 [FitSheet]`, đồng thời là khoá nhớ nấc lần trước.
    let label: String
    /// Nấc trước khi đo được lần đầu trong phiên (= nấc cũ của sheet: `.medium` hay `.large`).
    let fallback: PresentationDetent

    /// Nấc vừa khít; 0 = chưa có.
    @State private var height: CGFloat
    @State private var selection: PresentationDetent?
    @State private var isOpening = true
    @State private var isKeyboardVisible = false
    /// Số đo mới nhất chưa áp (lúc đang trượt lên / bàn phím hiện).
    @State private var pending: CGFloat = 0
    @State private var logLines = 0

    /// Nấc thấp nhất cho phép (tránh sheet tí hon khi số đo hỏng).
    private static let minimumHeight: CGFloat = 160
    private static let lowerThreshold: CGFloat = 8
    private static let maxLogLines = 4
    /// Sheet trượt lên mất ~0,4 s; `viewDidAppear` của đầu dò không tới thì sau chừng này coi như đã mở xong.
    private static let openingFallback: TimeInterval = 0.8
    /// Nấc vừa khít gần nhất theo `label` trong phiên app. Chỉ đọc / ghi trên main (view của sheet).
    private static var openingHeights: [String: CGFloat] = [:]

    init(label: String, fallback: PresentationDetent) {
        self.label = label
        self.fallback = fallback
        _height = State(initialValue: Self.openingHeights[label] ?? 0)
    }

    func body(content: Content) -> some View {
        content
            .background(FittedScrollSheetProbe { measured in record(measured) })
            .background(
                FittedSheetOpeningProbe { finishOpening() }
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            )
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.openingFallback) { finishOpening() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                if !isKeyboardVisible { isKeyboardVisible = true }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                guard isKeyboardVisible else { return }
                isKeyboardVisible = false
                applyPending()
            }
            .presentationDetents(detents, selection: selectionBinding)
    }

    private var detents: Set<PresentationDetent> {
        height > 0 ? [.height(height), .large] : [fallback, .large]
    }

    private var defaultSelection: PresentationDetent {
        height > 0 ? .height(height) : fallback
    }

    private var selectionBinding: Binding<PresentationDetent> {
        Binding(get: { selection ?? defaultSelection }, set: { selection = $0 })
    }

    private func record(_ measured: CGFloat) {
        pending = measured
        guard !isOpening, !isKeyboardVisible else { return }
        apply(measured)
    }

    private func finishOpening() {
        guard isOpening else { return }
        isOpening = false
        applyPending()
    }

    private func applyPending() {
        guard pending > 0, !isOpening, !isKeyboardVisible else { return }
        apply(pending)
    }

    private func apply(_ measured: CGFloat) {
        let target = max(measured.rounded(.up), Self.minimumHeight)
        let delta = target - height
        guard height == 0 || delta > 0.5 || delta <= -Self.lowerThreshold else { return }
        // Chỉ dời lựa chọn khi đang ở nấc mặc định / nấc vừa khít cũ — người dùng kéo `.large` thì để yên.
        let follows = (selection ?? defaultSelection) == defaultSelection
        if logLines < Self.maxLogLines {
            logLines += 1
            AppLogger.shared.log("📐 [FitSheet] \(label): \(Int(height)) ⇒ \(Int(target)) (đo \(Int(measured)))")
        }
        height = target
        Self.openingHeights[label] = target
        if follows { selection = .height(target) }
    }
}

extension View {
    /// Sheet `Form` / `List` / `ScrollView` cao vừa nội dung — xem `FittedScrollSheetModifier`. Gắn trên `Form` /
    /// `ScrollView`, bỏ `.presentationDetents` cũ.
    func fittedScrollSheet(_ label: String, fallback: PresentationDetent = .medium) -> some View {
        modifier(FittedScrollSheetModifier(label: label, fallback: fallback))
    }
}
