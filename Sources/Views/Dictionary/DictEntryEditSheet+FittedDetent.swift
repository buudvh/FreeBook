import SwiftUI
import UIKit

/// Màn Sửa từ có **hàng phụ** (`accessoryRows` ở chế độ từ điển — hai hàng "Tiền tố" / "Hậu tố" khi mở từ màn duyệt Lọc
/// name local; mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2, mục C10) và màn Sửa từ **chế độ danh sách**
/// (Hậu tố, Tiền tố, Không phải name, Danh sách họ, token tùy chọn — cả lúc Sửa lẫn Thêm; 2026-11-29, anh Bửu: "Tôi yêu cầu
/// sheet sửa từ hiển thị vừa đủ sao bạn làm full") mở ở nấc **cao đúng nội dung** — từ tiêu đề tới nút Cập nhật / Thêm + hàng
/// tra cứu ngoài —, tối đa toàn màn, vẫn kéo lên `.large` được. Luồng AI và từ điển giữ nấc cũ (`.medium`/`.large`).
///
/// **Luật chọn nấc là cơ chế chuẩn chung của app** (1.3.1191, `FittedSheetSizer` + `.fittedSheetDetents` — trước đó là bộ
/// `FittedDetent` riêng ở file này, chính là bộ được lấy làm chuẩn): nhớ chiều cao qua các lần mở app, chỉ đổi nấc khi sheet
/// đã trình bày xong, theo nội dung cả hai chiều, giữ nấc lúc bàn phím hiện / có sheet con phủ lên, đổi nấc co giãn mượt. Lịch
/// sử từng luật: 1.3.1114 (vừa khít), 1.3.1169 (hai chiều), 1.3.1171 (chờ trình bày xong), 1.3.1172 (bàn phím), 1.3.1176
/// (sheet con), 1.3.1189 (nhớ qua lần mở app — "nháy như tải lại" của màn Thêm hậu tố).
///
/// Chỉ **cách đo** là riêng của màn này (iOS 17: `GeometryReader` + `PreferenceKey`): phần đầu sheet ngoài vùng cuộn = nấc lúc
/// mở (đã biết số: chiều cao đã nhớ hoặc 420) − số đo vùng cuộn **đầu tiên**, một lần rồi giữ (ra ngoài 44–110 ⇒ 56); cộng
/// chiều cao tự nhiên của nội dung trong `ScrollView` (số đo lúc khung hẹp hơn 240 bỏ — lượt bố cục tạm). Không dùng đầu dò
/// UIKit của `.fittedSheet` vì nó tính thêm vùng vạch home (~34 pt) — anh Bửu từng chê màn này cao.
extension DictEntryEditSheet {
    /// Tên cũ — trạng thái nấc là `FittedSheetSizer` chung.
    typealias FittedDetent = FittedSheetSizer

    /// `true` ⇒ mở nấc vừa khít (chế độ từ điển có hàng phụ, hoặc chế độ danh sách). `accessoryRows` / `listMode` là `let` ⇒
    /// nhánh cố định suốt đời sheet.
    var usesFittedDetent: Bool { accessoryRows != nil || listMode != nil }

    /// Chỉ số đo đầu tiên được dùng ⇒ sau đó thôi ghi `@State` (khung co / giãn theo bàn phím không làm sheet vẽ lại thừa).
    func fittedViewportHeightDidChange(_ height: CGFloat) {
        guard usesFittedDetent, fitting.needsViewport else { return }
        withAnimation(FittedSheetSizer.fitAnimation) { fitting.recordViewport(height) }
    }

    func fittedContentHeightDidChange(_ height: CGFloat) {
        guard usesFittedDetent else { return }
        withAnimation(FittedSheetSizer.fitAnimation) { fitting.recordContent(height) }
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

extension FittedSheetSizer {
    /// Nấc lúc mở khi kiểu màn chưa từng đo trên máy (≈ nửa màn, nhỏ hơn nấc toàn màn của mọi iPhone dọc).
    static let dictEntryEditInitialHeight: CGFloat = 420

    /// Trạng thái nấc của màn Sửa từ. Khoá nhớ chiều cao theo kiểu màn: `list` / `accessory` / `badge` / kiểu mở — thêm với ô
    /// chữ gốc trống (`new`), **thêm từ một name** (`source`), sửa mục có sẵn (`edit`) — cùng kiểu ⇒ chiều cao gần như nhau.
    init(list: DictEntryEditListMode?, accessory: Bool, badge: String?, isNew: Bool) {
        let mode = isNew ? "new" : (list?.addsFromSource == true ? "source" : "edit")
        let key = "Sửa từ|\(list != nil ? "list" : "dict")|\(accessory ? "accessory" : "-")|\(badge ?? "")|\(mode)"
        self.init(key: key, fallbackHeight: Self.dictEntryEditInitialHeight)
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

    /// Bộ nấc của màn Sửa từ: có hàng phụ hoặc chế độ danh sách ⇒ cơ chế chuẩn (`fittedSheetDetents`); từ điển `.medium` +
    /// `.large`. `isListMode` chỉ còn dùng khi `fits == false` (không xảy ra với danh sách).
    @ViewBuilder
    func dictEntryEditDetents(
        fits: Bool,
        isListMode: Bool,
        fitting: Binding<FittedSheetSizer>
    ) -> some View {
        if fits {
            fittedSheetDetents(fitting)
        } else {
            presentationDetents(isListMode ? [.large] : Set<PresentationDetent>([.medium, .large]))
        }
    }
}
