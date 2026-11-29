import SwiftUI

/// Sheet ngắn dựng bằng **`Form` / `List` / `ScrollView`** mở ở nấc **cao đúng nội dung** + `.large` (1.3.1170, anh Bửu:
/// "Dò lại các sheet khác trong app xem cái nào cần sửa lại k" — sau khi xác nhận cách đo của màn Sửa từ ở 1.3.1169).
/// `Form` / `List` là bảng UIKit nên `GeometryReader` không đo được chiều cao tự nhiên ⇒ đầu dò UIKit
/// (`FittedScrollSheetProbe`) đọc `contentSize` của khung cuộn chính + phần ngoài khung (thanh tiêu đề, lề an toàn).
///
/// Luật giống bộ đo của màn Sửa từ (`ui-conventions.md` › "Sheet cao vừa nội dung"): bỏ số đo lúc khung còn hẹp; theo nội
/// dung **cả hai chiều** (cao lên nâng ngay, thấp đi ≥ 8pt thì hạ); không đo phần ngoài khung lúc bàn phím đang hiện.
/// Chưa đo được (không thấy khung cuộn…) ⇒ giữ nấc cũ của sheet (`fallback`) nên không tệ hơn trước. Người dùng kéo nấc
/// khác thì không bị kéo về.
///
/// Gắn **trên `Form` / `ScrollView`** (bên trong `NavigationStack` nếu có — đầu dò phải nằm cùng bộ điều khiển với khung
/// cuộn), thay cho `.presentationDetents` cũ của sheet.
struct FittedScrollSheetModifier: ViewModifier {
    /// Tên sheet trong dòng log `📐 [FitSheet]`.
    let label: String
    /// Nấc trước khi đo được (= nấc cũ của sheet: `.medium` hay `.large`).
    let fallback: PresentationDetent

    /// Nấc vừa khít; 0 = chưa đo.
    @State private var height: CGFloat = 0
    @State private var selection: PresentationDetent?
    @State private var logLines = 0

    /// Nấc thấp nhất cho phép (tránh sheet tí hon khi số đo hỏng).
    private static let minimumHeight: CGFloat = 160
    private static let lowerThreshold: CGFloat = 8
    private static let maxLogLines = 4

    func body(content: Content) -> some View {
        content
            .background(FittedScrollSheetProbe { target in apply(target) })
            .presentationDetents(detents, selection: selectionBinding)
    }

    private var detents: Set<PresentationDetent> {
        height > 0 ? [.height(height), .large] : [fallback, .large]
    }

    private var selectionBinding: Binding<PresentationDetent> {
        Binding(
            get: { selection ?? (height > 0 ? .height(height) : fallback) },
            set: { selection = $0 }
        )
    }

    private func apply(_ measured: CGFloat) {
        let target = max(measured.rounded(.up), Self.minimumHeight)
        let delta = target - height
        guard height == 0 || delta > 0.5 || delta <= -Self.lowerThreshold else { return }
        // Chỉ dời lựa chọn khi đang ở nấc mặc định / nấc vừa khít cũ — người dùng kéo `.large` thì để yên.
        let current = selection ?? (height > 0 ? .height(height) : fallback)
        let follows = current == (height > 0 ? .height(height) : fallback)
        if logLines < Self.maxLogLines {
            logLines += 1
            AppLogger.shared.log("📐 [FitSheet] \(label): \(Int(height)) ⇒ \(Int(target)) (đo \(Int(measured)))")
        }
        height = target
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
