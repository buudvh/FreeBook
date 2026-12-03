import SwiftUI
import UIKit

/// **Sheet đo trước khi mở** (1.3.1193, anh Bửu duyệt "đo trước + nhớ", đợt 1: sheet hub, đĩa nghe nhạc / truyện, sheet "+"
/// kiểu hub, "đang đọc chương này"). Sheet `.sheet` của SwiftUI chỉ biết chiều cao nội dung **sau khi** đã trượt lên ⇒ lần mở
/// đầu luôn trượt ở nấc tạm rồi mới chỉnh. Ở đây nội dung SwiftUI được dựng trong `UIHostingController`, **đo bằng
/// `sizeThatFits` trước khi `present`** rồi gán nấc tự định nghĩa (`Detent.custom`) đúng chiều cao đó ⇒ sheet trượt lên đúng
/// ngay, kể cả lần đầu (cách của FittedSheets / PanModal — tính chiều cao tự nhiên trước khi trình bày).
///
/// - Nội dung phải **không cuộn** (VStack…): `Form` / `List` / `ScrollView` không có chiều cao tự nhiên. Nội dung có thể cao
///   hơn màn (sheet hub nhiều tác vụ) ⇒ `scrollsWhenTall`: vừa thì vẽ thẳng, quá thì bọc `ScrollView` (`ViewThatFits`).
///   `alwaysScrolls` (1.3.1197, sheet kính đo trước có ô nhập): **luôn** bọc `ScrollView` — cấu trúc cây không bao giờ đổi
///   (bàn phím làm khung thấp đi thì `ViewThatFits` đổi nhánh ⇒ dựng lại nội dung, ô nhập mất focus); chiều cao tự nhiên
///   của `ScrollView` = chiều cao nội dung nên đo trước vẫn đúng.
/// - Sau khi mở, nội dung đổi chiều cao (thêm tác vụ, câu dài hơn…) ⇒ `invalidateDetents()` trong `animateChanges` — co
///   giãn mượt. Nấc là **chiều cao trong vùng an toàn** của sheet (vạch home do hệ thống cộng thêm), như `.height` của SwiftUI.
/// - Trang lớn trong sheet (Thông báo của hub, "Từ URL" của sheet "+") ⇒ nội dung gọi `premeasuredSheetActions.setLarge(true)`
///   ⇒ **chỉ còn** nấc `.large` (1.3.1216, anh Bửu: "sheet thông báo chỉ có nấc cao nhất thôi, bỏ nấc giữa màn hình" —
///   trước đó giữ cả nấc vừa khít của trang nhỏ nên kéo xuống thì dừng giữa màn); nội dung khi đó được trải hết chiều cao
///   (không đo). Kéo xuống từ trang lớn là đóng sheet.
/// - Kiểu sheet: thanh kéo, bo 16, nền do nơi trình bày truyền vào (kính `DrawerGlassSheetBackground`), hosting trong suốt —
///   các `presentation…` của SwiftUI trong nội dung không có tác dụng ở đây (chỉ còn cho đường lùi `.sheet`).
/// - Nội dung đổi chiều cao **trong lúc** sheet đang trượt lên ⇒ để dành, áp ở `viewDidAppear` (đổi nấc giữa lúc trượt là giật).
/// - Log `📐 [PreSheet] <tên>: …` (đo trước, đo lại sau khi mở, đổi trang lớn). Số đo được nhớ theo tên
///   (`SheetHeightMemory`, khoá `PreSheet|<tên>`) chỉ để dự phòng khi đo hỏng.
@MainActor
final class PremeasuredSheetController: UIHostingController<AnyView>, UISheetPresentationControllerDelegate {
    nonisolated static let fittedDetentId = UISheetPresentationController.Detent.Identifier("premeasuredFitted")
    /// Chiều cao đề xuất "không giới hạn" khi đo trước (bố cục gốc trả chiều cao tự nhiên của nội dung).
    nonisolated static let unboundedHeight: CGFloat = 100_000
    /// Chiều cao khi chưa đo được và chưa từng nhớ (≈ nửa màn).
    private static let fallbackHeight: CGFloat = 420
    private static let maxLogLines = 6

    let key: String
    /// Người dùng vuốt đóng (UIKit báo) — nơi trình bày hạ cờ + chạy việc sau khi đóng.
    var onDismissedByUser: (() -> Void)?
    /// Nội dung xin đóng (`premeasuredSheetActions.dismiss`, 1.3.1196) ⇒ nơi trình bày hạ cờ ⇒ đóng có hiệu ứng + `onDismiss`.
    var requestDismiss: (() -> Void)?
    /// Việc chạy **sau khi sheet đóng xong**, ngay trước `onDismiss` của nơi trình bày (`premeasuredSheetActions.dismissThen`,
    /// 1.3.1198) — vd thao tác của sheet Tuỳ chọn truyện mở tiếp sheet / trang khác từ màn gọi.
    var afterDismiss: (() -> Void)?

    /// Chiều cao nấc vừa khít (tham chiếu riêng để bộ tính nấc của UIKit đọc, không chạm actor).
    private let fitted = HeightBox()
    private var isLarge: Bool
    /// Chỉ đổi nấc theo nội dung khi sheet đã trình bày xong (đổi giữa lúc trượt lên là giật); số đo trong lúc đó để dành.
    private var hasAppeared = false
    private var pendingHeight: CGFloat?
    private var scrollsWhenTall = false
    private var alwaysScrolls = false
    private var content = AnyView(EmptyView())
    private var background = AnyView(EmptyView())
    private var logLines = 0

    /// `startsLarge`: mở thẳng ở trang lớn (hub mở thẳng trang Thông báo) ⇒ nấc `.large`, không đo.
    init(key: String, startsLarge: Bool) {
        self.key = key
        self.isLarge = startsLarge
        super.init(rootView: AnyView(EmptyView()))
        modalPresentationStyle = .pageSheet
    }

    @MainActor required dynamic init?(coder: NSCoder) {
        fatalError("init(coder:) không dùng")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
    }

    /// Sheet bị đóng bằng đường **khác** nơi trình bày (vd `@Environment(\.dismiss)` của SwiftUI trong nội dung) ⇒ báo như
    /// người dùng vuốt đóng (hạ cờ + `onDismiss`) — kẻo cờ kẹt "đang mở". Nơi trình bày tự đóng thì đã gỡ `onDismissedByUser`.
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        guard isBeingDismissed || presentingViewController == nil, let callback = onDismissedByUser else { return }
        onDismissedByUser = nil
        callback()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasAppeared else { return }
        hasAppeared = true
        if let pending = pendingHeight {
            pendingHeight = nil
            contentHeightDidChange(pending)
        }
    }

    /// Thay nội dung (mỗi lượt vẽ của nơi trình bày) — SwiftUI giữ trạng thái vì cấu trúc không đổi.
    func setContent(_ content: AnyView, background: AnyView, scrollsWhenTall: Bool, alwaysScrolls: Bool = false) {
        self.content = content
        self.background = background
        self.scrollsWhenTall = scrollsWhenTall
        self.alwaysScrolls = alwaysScrolls
        rebuild()
    }

    /// Đo trước với bề ngang `width` rồi đặt nấc — gọi **trước** `present`.
    func premeasure(width: CGFloat) {
        if isLarge {
            fitted.value = SheetHeightMemory.height(for: storageKey) ?? Self.fallbackHeight
            log("mở thẳng trang lớn")
        } else {
            fitted.value = measure(width: width) ?? SheetHeightMemory.height(for: storageKey) ?? Self.fallbackHeight
        }
        configureSheet()
    }

    /// Nội dung (đã mở) báo chiều cao tự nhiên mới ⇒ đổi nấc mượt.
    func contentHeightDidChange(_ height: CGFloat) {
        let target = height.rounded(.up)
        guard !isLarge, target > 40, target < Self.unboundedHeight - 1 else { return }
        guard hasAppeared else {
            pendingHeight = target
            return
        }
        guard abs(target - fitted.value) > 0.5 else { return }
        log("nội dung đổi \(Int(fitted.value)) ⇒ \(Int(target))")
        fitted.value = target
        SheetHeightMemory.remember(target, for: storageKey)
        guard let sheet = sheetPresentationController, presentingViewController != nil, !isBeingDismissed else { return }
        sheet.animateChanges { sheet.invalidateDetents() }
    }

    /// Trang lớn trong sheet (Thông báo, "Từ URL"…) ⇒ nấc `.large`; về trang nhỏ ⇒ **đo trang nhỏ trước** rồi về nấc vừa
    /// khít (một lần co, không co về số cũ rồi mới chỉnh).
    func setLarge(_ large: Bool) {
        guard large != isLarge, !isBeingDismissed else { return }
        isLarge = large
        log(large ? "sang trang lớn" : "về trang nhỏ")
        rebuild()
        if !large, let measured = measure(width: view.bounds.width) {
            fitted.value = measured
        }
        guard let sheet = sheetPresentationController else { return }
        sheet.animateChanges {
            sheet.detents = detents
            sheet.selectedDetentIdentifier = large ? .large : Self.fittedDetentId
        }
    }

    // MARK: - UISheetPresentationControllerDelegate

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        let callback = onDismissedByUser
        onDismissedByUser = nil
        callback?()
    }

    // MARK: - Nội bộ

    private var storageKey: String { "PreSheet|" + key }

    /// Chiều cao tự nhiên của nội dung với bề ngang `width` (bố cục gốc trả đúng số đó khi được đề xuất "không giới hạn").
    /// Hỏng (0, quá cao, bề ngang 0) ⇒ `nil`. Đo được thì nhớ — lần sau đo hỏng còn có số dự phòng.
    private func measure(width: CGFloat) -> CGFloat? {
        guard width > 0 else { return nil }
        let measured = sizeThatFits(in: CGSize(width: width, height: Self.unboundedHeight)).height.rounded(.up)
        guard measured > 40, measured < Self.unboundedHeight - 1 else {
            log("đo hỏng (\(Int(measured)), rộng \(Int(width)))")
            return nil
        }
        log("đo \(Int(measured)) (rộng \(Int(width)))")
        SheetHeightMemory.remember(measured, for: storageKey)
        return measured
    }

    private var detents: [UISheetPresentationController.Detent] {
        let box = fitted
        let fittedDetent = UISheetPresentationController.Detent.custom(identifier: Self.fittedDetentId) { context in
            min(box.value, context.maximumDetentValue)
        }
        return isLarge ? [.large()] : [fittedDetent]
    }

    private func configureSheet() {
        guard let sheet = sheetPresentationController else { return }
        sheet.delegate = self
        sheet.prefersGrabberVisible = true
        sheet.preferredCornerRadius = 16
        sheet.detents = detents
        sheet.selectedDetentIdentifier = isLarge ? .large : Self.fittedDetentId
    }

    /// Dựng gốc của sheet. Cấu trúc cây **không đổi** theo trang lớn / nhỏ (chỉ đổi tham số) ⇒ trạng thái SwiftUI của nội
    /// dung (trang con đang mở…) giữ nguyên khi đổi nấc.
    private func rebuild() {
        let actions = Actions(isPremeasured: true, setLarge: { [weak self] large in
            // Gọi từ trong lượt cập nhật của SwiftUI ⇒ đổi nấc ở nhịp sau.
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.setLarge(large) }
            }
        }, dismiss: { [weak self] in
            self?.requestDismiss?()
        }, dismissThen: { [weak self] after in
            self?.afterDismiss = after
            self?.requestDismiss?()
        })
        let layout = RootLayout(fills: isLarge, onNaturalHeight: { [weak self] natural in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.contentHeightDidChange(natural) }
            }
        })
        let fills = isLarge
        let content = self.content
        let background = self.background
        let scrolls = scrollsWhenTall
        let always = alwaysScrolls
        rootView = AnyView(
            layout {
                if always {
                    ScrollView { content }
                        .scrollBounceBehavior(.basedOnSize)
                        .scrollDismissesKeyboard(.interactively)
                } else if scrolls {
                    // Vừa khung ⇒ vẽ thẳng; cao hơn khung ⇒ bọc `ScrollView`. Trang lớn: chiều cao lý tưởng 0 ⇒ luôn chọn
                    // nhánh đầu, trải hết khung (không lồng `ScrollView` quanh trang tự cuộn).
                    ViewThatFits(in: .vertical) {
                        content
                            .frame(idealHeight: fills ? 0 : nil, maxHeight: fills ? .infinity : nil, alignment: .top)
                        ScrollView { content }
                            .scrollBounceBehavior(.basedOnSize)
                    }
                } else {
                    content
                }
            }
            .environment(\.premeasuredSheetActions, actions)
            .background { background.ignoresSafeArea() }
        )
    }

    private func log(_ message: String) {
        guard logLines < Self.maxLogLines else { return }
        logLines += 1
        AppLogger.shared.log("📐 [PreSheet] \(key): " + message)
    }

    /// Ô chứa chiều cao nấc cho bộ tính nấc của UIKit (closure không gắn actor).
    final class HeightBox: @unchecked Sendable {
        var value: CGFloat = 0
    }

    /// Việc nội dung sheet đo trước nhờ nơi trình bày làm (`\.premeasuredSheetActions`). Ngoài sheet đo trước (đường lùi
    /// `.sheet`) ⇒ `isPremeasured == false`, `setLarge` không làm gì.
    struct Actions {
        var isPremeasured = false
        var setLarge: (Bool) -> Void = { _ in }
        /// Đóng sheet đo trước (thay `@Environment(\.dismiss)` — SwiftUI không quản lượt trình bày UIKit này). Ngoài sheet đo
        /// trước không làm gì: nội dung dùng được cả hai đường thì gọi `dismiss()` của SwiftUI khi `isPremeasured == false`.
        var dismiss: () -> Void = {}
        /// Như `dismiss` rồi chạy việc **sau khi đóng xong** (trước `onDismiss` của nơi trình bày). Trình bày tiếp (sheet,
        /// trang) từ màn gọi trong lúc sheet UIKit này còn đang đóng là hai lượt chọi nhau ⇒ lượt mới không hiện.
        var dismissThen: (@escaping () -> Void) -> Void = { _ in }

        fileprivate struct Key: EnvironmentKey {
            static let defaultValue = Actions()
        }
    }

    /// Bố cục gốc của sheet đo trước: hỏi chiều cao **tự nhiên** của nội dung (đề xuất chiều cao `nil`). Được đề xuất chiều
    /// cao "không giới hạn" (lúc đo trước) ⇒ trả đúng chiều cao tự nhiên; trong sheet thật ⇒ lấp khung, nội dung **bám mép
    /// trên** với chiều cao tự nhiên (hoặc trải hết khung khi `fills` — trang lớn), và báo chiều cao tự nhiên mỗi lần bố cục.
    struct RootLayout: Layout {
        let fills: Bool
        let onNaturalHeight: (CGFloat) -> Void

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let child = subviews.first else { return .zero }
            let natural = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
            let width = proposal.width ?? natural.width
            if let height = proposal.height, height < PremeasuredSheetController.unboundedHeight {
                return CGSize(width: width, height: height)
            }
            return CGSize(width: width, height: natural.height)
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            guard let child = subviews.first else { return }
            let natural = child.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if !fills { onNaturalHeight(natural.height) }
            let height = fills ? bounds.height : min(natural.height, bounds.height)
            child.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: height))
        }
    }
}

extension PremeasuredSheetController.Actions {
    /// Đóng sheet đang chứa nội dung: sheet đo trước ⇒ nơi trình bày (`dismiss`); sheet SwiftUI thường ⇒ `fallback` (thường là
    /// `@Environment(\.dismiss)`). Dùng cho view mở được cả hai đường (1.3.1200).
    @MainActor
    func close(fallback: DismissAction) {
        if isPremeasured { dismiss() } else { fallback() }
    }
}

extension EnvironmentValues {
    var premeasuredSheetActions: PremeasuredSheetController.Actions {
        get { self[PremeasuredSheetController.Actions.Key.self] }
        set { self[PremeasuredSheetController.Actions.Key.self] = newValue }
    }
}
