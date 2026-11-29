import SwiftUI

/// Màn Sửa từ có **hàng phụ** (`accessoryRows` ở chế độ từ điển — hai hàng "Tiền tố" / "Hậu tố" khi mở từ màn duyệt Lọc
/// name local; mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2, mục C10) và màn Sửa từ **chế độ danh sách**
/// (Hậu tố, Tiền tố, Không phải name, Danh sách họ, token tùy chọn — cả lúc Sửa lẫn Thêm; 2026-11-29, anh Bửu: "Tôi yêu cầu
/// sheet sửa từ hiển thị vừa đủ sao bạn làm full", trước đó danh sách luôn mở toàn màn) mở ở nấc **cao đúng nội dung** — từ
/// tiêu đề tới nút Cập nhật / Thêm + hàng tra cứu ngoài —, tối đa toàn màn, vẫn kéo lên `.large` được. Luồng AI và từ điển
/// giữ nấc cũ (`.medium`/`.large`).
///
/// Cách đo (iOS 17: `GeometryReader` + `PreferenceKey`, `onGeometryChange` cần iOS 18):
/// - Sheet mở ở nấc tạm **đã biết giá trị** (`FittedDetent.initialHeight`) ⇒ số đo đầu tiên của vùng cuộn cho ra phần đầu
///   sheet ngoài vùng cuộn (thanh tiêu đề, và lề dưới nếu nấc có tính) = nấc tạm − vùng cuộn, **một lần rồi giữ**. Không
///   phải luật "nấc `.height` có tính lề dưới hay không", cũng không lấy hai số đo ở hai callback khác nhau (cặp lệch nhịp
///   lúc bàn phím trượt lên sẽ thổi phồng phần đầu). Lúc mở, luồng có hàng phụ không tự focus ô nào nên chưa có bàn phím;
///   danh sách lúc Thêm focus ô chữ gốc ở lượt sau `onAppear` — số đo đầu dính bàn phím thì phần đầu ra ngoài khoảng ⇒ số
///   mặc định.
/// - Nấc vừa khít = phần đầu + chiều cao tự nhiên của nội dung trong `ScrollView` (không đổi theo bàn phím). **Theo nội dung
///   cả hai chiều** (1.3.1169, anh Bửu: "Sheet sửa từ, thêm từ còn quá cao, yêu cầu mấy lần cũng ko cải thiện được"): bản
///   1.3.1114–1168 khớp lần đầu rồi **chỉ nâng** — lần đo đầu rơi vào lúc sheet vừa mở, bố cục chưa ổn định (khung còn hẹp
///   nên chữ xuống nhiều dòng, dòng thông báo / ô gõ chữ gốc còn hiện) ⇒ nấc chốt cao hơn nội dung thật ~150pt rồi không
///   bao giờ hạ. Nay: số đo nội dung lúc khung còn hẹp hơn `minContentWidth` bị bỏ (`dictEntryEditMeasuredHeight(minWidth:)`);
///   nội dung cao lên ⇒ nâng ngay, thấp đi ≥ `lowerThreshold` ⇒ hạ (lệch nhỏ bỏ qua để gõ chữ không làm sheet rung). Bàn
///   phím không đổi chiều cao tự nhiên của nội dung nên hiện / ẩn bàn phím không đổi nấc. Mỗi lần đổi nấc ghi một dòng
///   `📐 [DictEdit]` (tối đa `maxLogLines` dòng mỗi lần mở) để soi trên máy.
/// - Nấc đang chọn luôn nằm trong bộ nấc: nấc vừa khít đổi thì chỉ dời lựa chọn khi nó đang ở nấc vừa khít cũ; người dùng
///   đã kéo lên `.large` thì để yên.
extension DictEntryEditSheet {
    /// `true` ⇒ mở nấc vừa khít (chế độ từ điển có hàng phụ, hoặc chế độ danh sách). `accessoryRows` / `listMode` là `let` ⇒
    /// nhánh cố định suốt đời sheet.
    var usesFittedDetent: Bool { accessoryRows != nil || listMode != nil }

    func fittedViewportHeightDidChange(_ height: CGFloat) {
        guard usesFittedDetent else { return }
        fitting.recordViewport(height)
    }

    func fittedContentHeightDidChange(_ height: CGFloat) {
        guard usesFittedDetent else { return }
        fitting.recordContent(height)
    }

    /// Trạng thái nấc vừa khít (một `@State` của sheet).
    struct FittedDetent {
        /// Nấc tạm lúc mở, trước khi đo (≈ nửa màn, nhỏ hơn nấc toàn màn của mọi iPhone dọc).
        static let initialHeight: CGFloat = 420
        /// Phần đầu đo được ngoài khoảng này ⇒ dùng số mặc định. Sàn 44 = ít nhất một thanh điều hướng: nấc tạm bị hệ thống
        /// kẹp (máy nằm ngang…) hay khung vùng cuộn tính cả chỗ thanh tiêu đề sẽ cho số ~0 / ~34 (lề dưới), dùng là nội
        /// dung bị thanh tiêu đề che. Trần 110 = thanh tiêu đề (~56) + lề dưới (34) + dư (1.3.1169 hạ từ 140: phần đầu đo
        /// nhầm từng cộng thêm tới ~80pt vào nấc).
        static let headerRange: ClosedRange<CGFloat> = 44...110
        static let fallbackHeader: CGFloat = 56
        /// Nội dung đo lúc khung hẹp hơn chừng này (lượt bố cục tạm khi sheet vừa mở) không dùng — iPhone hẹp nhất 320pt
        /// trừ lề 2 × 16 còn 288.
        static let minContentWidth: CGFloat = 240
        /// Hạ nấc chỉ khi nội dung thấp đi ít nhất chừng này.
        static let lowerThreshold: CGFloat = 8
        static let maxLogLines = 6

        /// Nấc vừa khít đang dùng (nấc tạm cho tới lần khớp đầu).
        private(set) var height: CGFloat = FittedDetent.initialHeight
        var selection: PresentationDetent = .height(FittedDetent.initialHeight)
        /// Phần đầu sheet ngoài vùng cuộn — tính một lần từ số đo vùng cuộn đầu tiên.
        private var header: CGFloat?
        /// Số đo vùng cuộn đầu tiên (chỉ để ghi log lần khớp đầu).
        private var openViewport: CGFloat = 0
        private var contentHeight: CGFloat = 0
        private var hasFitted = false
        private var logLines = 0

        var detents: Set<PresentationDetent> { [.height(height), .large] }

        mutating func recordViewport(_ viewport: CGFloat) {
            guard header == nil, viewport > 0 else { return }
            openViewport = viewport
            let measured = height - viewport
            header = Self.headerRange.contains(measured) ? measured : Self.fallbackHeader
            refit()
        }

        mutating func recordContent(_ content: CGFloat) {
            guard content > 0 else { return }
            contentHeight = content
            refit()
        }

        private mutating func refit() {
            guard let header, contentHeight > 0 else { return }
            let target = (header + contentHeight).rounded(.up)
            // Nâng khi cao hơn > 0,5pt; hạ khi thấp hơn ≥ `lowerThreshold` (lần đầu: lệch nào cũng khớp).
            let delta = target - height
            let shouldApply = hasFitted ? (delta > 0.5 || delta <= -Self.lowerThreshold) : abs(delta) > 0.5
            if !hasFitted || (shouldApply && logLines < Self.maxLogLines) {
                logLines += 1
                let headerSource = Self.initialHeight - openViewport == header ? "đo" : "mặc định"
                let message: String = "📐 [DictEdit] Nấc vừa khít \(hasFitted ? "đổi" : "lần đầu"): \(Int(height)) ⇒ \(Int(target))"
                    + " · vùng cuộn đầu \(Int(openViewport)) · phần đầu \(Int(header)) (\(headerSource))"
                    + " · nội dung \(Int(contentHeight))"
                AppLogger.shared.log(message)
            }
            hasFitted = true
            guard shouldApply else { return }
            let followsFitted = selection == .height(height)
            height = target
            if followsFitted { selection = .height(target) }
        }
    }

    /// Chiều cao tự nhiên của nội dung trong `ScrollView`.
    struct FittedContentHeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    /// Chiều cao vùng cuộn (khung của `ScrollView`). Key riêng: con của `ScrollView` cũng phát `FittedContentHeightKey`
    /// lên tới đó, dùng chung một key thì `onPreferenceChange` của vùng cuộn nhận lẫn số của nội dung.
    struct FittedViewportHeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }
}

extension View {
    /// Đo chiều cao của view này (`GeometryReader` nền + `PreferenceKey`) — dùng cho nấc vừa khít của màn Sửa từ. `minWidth`
    /// > 0 ⇒ lúc khung hẹp hơn thì báo 0 (bên nhận bỏ qua) — lượt bố cục tạm khi sheet vừa mở cho chiều cao sai.
    func dictEntryEditMeasuredHeight<Key: PreferenceKey>(
        _ key: Key.Type,
        minWidth: CGFloat = 0,
        perform action: @escaping (CGFloat) -> Void
    ) -> some View where Key.Value == CGFloat {
        background(
            GeometryReader { proxy in
                Color.clear.preference(key: key, value: proxy.size.width >= minWidth ? proxy.size.height : 0)
            }
        )
        .onPreferenceChange(key) { value in action(value) }
    }

    /// Bộ nấc của màn Sửa từ: có hàng phụ hoặc chế độ danh sách ⇒ nấc vừa khít + `.large` (`DictEntryEditSheet.FittedDetent`);
    /// từ điển `.medium` + `.large`. `isListMode` chỉ còn dùng khi `fits == false` (không xảy ra với danh sách).
    @ViewBuilder
    func dictEntryEditDetents(
        fits: Bool,
        isListMode: Bool,
        fitting: Binding<DictEntryEditSheet.FittedDetent>
    ) -> some View {
        if fits {
            presentationDetents(fitting.wrappedValue.detents, selection: fitting.selection)
        } else {
            presentationDetents(isListMode ? [.large] : Set<PresentationDetent>([.medium, .large]))
        }
    }
}
