import SwiftUI
import UIKit

/// **`.fittedSheet(_:)` — cách chuẩn để một sheet cao vừa nội dung** (1.3.1191, thay `.fittedScrollSheet`, `.fittedSheetDetent`
/// và các bộ `GeometryReader` tự dựng). Luật chọn nấc ở `FittedSheetSizer`; số đo từ đầu dò UIKit `FittedScrollSheetProbe`
/// (khung cuộn dọc lớn nhất của sheet: `contentSize` + phần ngoài khung — thanh tiêu đề, lề an toàn).
///
/// Dùng:
/// - Sheet `Form` / `List` / `ScrollView`: gắn **trên** `Form` / `ScrollView` (trong `NavigationStack` nếu có — đầu dò phải
///   cùng bộ điều khiển với khung cuộn), bỏ `.presentationDetents` cũ.
/// - Sheet `VStack` (nội dung tự vẽ, không cuộn — sheet hub / đĩa nghe, sheet "+", panel bôi đen): `measuring: .content` ⇒
///   đo chiều cao tự nhiên của nội dung (`fixedSize` + `GeometryReader`), nội dung bám mép trên. Không bọc `ScrollView`
///   (cử chỉ kéo của thanh tua, ô nhập… giữ nguyên).
/// - `key`: tên sheet, duy nhất — khoá nhớ chiều cao (`SheetHeightMemory`) + nhãn log `📐 [FitSheet]`.
/// - `fallbackDetent`: nấc ở lần mở **đầu tiên trên máy** (chưa có chiều cao đã nhớ). `allowsLarge: false` ⇒ chỉ một nấc
///   (sheet điều khiển kiểu hub không kéo lên toàn màn).
/// Màn Sửa từ đo theo cách riêng nhưng dùng cùng luật qua `.fittedSheetDetents(_:)`.
struct FittedSheetModifier: ViewModifier {
    /// Nguồn số đo — cùng đổ vào một `FittedSheetSizer`.
    enum Measure {
        /// Khung cuộn chính của sheet (`Form` / `List` / `ScrollView`) — đầu dò UIKit.
        case scrollView
        /// Chiều cao tự nhiên của nội dung không cuộn (không có thanh tiêu đề của hệ thống).
        case content
    }

    @State private var sizer: FittedSheetSizer
    private let measure: Measure

    init(
        key: String,
        fallbackDetent: PresentationDetent,
        fallbackHeight: CGFloat?,
        allowsLarge: Bool,
        followsContent: Bool,
        measure: Measure
    ) {
        _sizer = State(initialValue: FittedSheetSizer(
            key: key,
            fallbackHeight: fallbackHeight,
            fallbackDetent: fallbackDetent,
            allowsLarge: allowsLarge,
            followsContent: followsContent
        ))
        self.measure = measure
    }

    func body(content: Content) -> some View {
        measured(content)
            .fittedSheetDetents($sizer)
    }

    @ViewBuilder
    private func measured(_ content: Content) -> some View {
        switch measure {
        case .scrollView:
            content
                .background(FittedScrollSheetProbe { total in
                    withAnimation(FittedSheetSizer.fitAnimation) { sizer.record(total: total) }
                })
        case .content:
            content
                .fixedSize(horizontal: false, vertical: true)
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: ContentHeightKey.self, value: proxy.size.height)
                    }
                )
                .onPreferenceChange(ContentHeightKey.self) { total in
                    withAnimation(FittedSheetSizer.fitAnimation) { sizer.record(total: total) }
                }
                // Sheet cao hơn nội dung (nấc tạm, bàn phím…) ⇒ nội dung bám mép trên, không trôi giữa.
                .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private struct ContentHeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    /// Bộ nấc + các mốc của `FittedSheetSizer` (đầu dò mở xong, bàn phím, sheet con phủ lên, nấc bị kéo) — phần chung của
    /// `.fittedSheet(_:)` và màn Sửa từ.
    struct Detents: ViewModifier {
        @Binding var sizer: FittedSheetSizer

        func body(content: Content) -> some View {
            content
                .presentationDetents(sizer.detents, selection: $sizer.selection)
                .background(
                    FittedSheetOpeningProbe(box: sizer.probe, onAppeared: finishOpening)
                        .frame(width: 0, height: 0)
                        .accessibilityHidden(true)
                )
                .onAppear {
                    DispatchQueue.main.asyncAfter(deadline: .now() + FittedSheetSizer.openingFallback) { finishOpening() }
                }
                // Bàn phím của sheet con (đang bị phủ) không tính; ẩn thì vẫn nhận — trạng thái không kẹt "đang hiện".
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                    guard !sizer.probe.isCovered, !sizer.isKeyboardVisible else { return }
                    sizer.setKeyboardVisible(true)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                    guard sizer.isKeyboardVisible else { return }
                    withAnimation(FittedSheetSizer.fitAnimation) { sizer.setKeyboardVisible(false) }
                }
                .onChange(of: sizer.selection) { _, detent in sizer.noteSelection(detent) }
                .onChange(of: sizer.isDeferredByCover) { _, deferred in
                    if deferred { Self.waitUntilUncovered($sizer) }
                }
        }

        /// Đã mở xong thì thôi (`viewDidAppear` chạy lại khi sheet / cover phủ lên đóng) — khỏi vẽ lại thừa.
        private func finishOpening() {
            guard sizer.isOpening else { return }
            withAnimation(FittedSheetSizer.fitAnimation) { sizer.finishOpening() }
            if let action = sizer.probe.afterOpening {
                sizer.probe.afterOpening = nil
                action(sizer.adjustedAtOpening)
            }
        }

        /// Đang chờ vì sheet con phủ lên ⇒ hỏi lại mỗi `coverPollInterval` giây; hết phủ thì áp số đo đã giữ.
        static func waitUntilUncovered(_ sizer: Binding<FittedSheetSizer>) {
            DispatchQueue.main.asyncAfter(deadline: .now() + FittedSheetSizer.coverPollInterval) {
                let probe = sizer.wrappedValue.probe
                guard probe.controller != nil, sizer.wrappedValue.isDeferredByCover else { return }
                if probe.isCovered {
                    waitUntilUncovered(sizer)
                } else {
                    withAnimation(FittedSheetSizer.fitAnimation) { sizer.wrappedValue.resumeAfterCover() }
                }
            }
        }
    }
}

extension View {
    /// Sheet cao vừa nội dung — cách chuẩn, xem `FittedSheetModifier`.
    /// `fallbackHeight`: chiều cao lần đầu trên máy (chưa có số đã nhớ) — tính riêng cho từng sheet (1.3.1202); `nil` ⇒
    /// `fallbackDetent`. `followsContent`: chế độ theo nội dung (luật cũ, chỉ panel bôi đen) — xem `FittedSheetSizer`.
    func fittedSheet(
        _ key: String,
        fallbackDetent: PresentationDetent = .medium,
        fallbackHeight: CGFloat? = nil,
        allowsLarge: Bool = true,
        followsContent: Bool = false,
        measuring measure: FittedSheetModifier.Measure = .scrollView
    ) -> some View {
        modifier(FittedSheetModifier(
            key: key,
            fallbackDetent: fallbackDetent,
            fallbackHeight: fallbackHeight,
            allowsLarge: allowsLarge,
            followsContent: followsContent,
            measure: measure
        ))
    }

    /// Kiểu sheet của các panel bôi đen (Dịch / Xoá từ rác / Copy gốc của Reader, panel Dịch của truyện tranh): thanh kéo,
    /// bo 16, nền đặc theo panel — đi cùng `.fittedSheet(_:measuring: .content)` (trước 1.3.1191 là `fittedSheetDetent`).
    func selectionSheetChrome(_ background: Color) -> some View {
        presentationDragIndicator(.visible)
            .presentationCornerRadius(16)
            .presentationBackground(background)
    }

    /// Bộ nấc theo một `FittedSheetSizer` do sheet tự giữ và tự cấp số đo (màn Sửa từ).
    func fittedSheetDetents(_ sizer: Binding<FittedSheetSizer>) -> some View {
        modifier(FittedSheetModifier.Detents(sizer: sizer))
    }
}
