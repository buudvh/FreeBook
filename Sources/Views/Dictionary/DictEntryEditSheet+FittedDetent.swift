import SwiftUI
import UIKit

/// Cách màn Sửa từ lên màn. Lịch sử: 1.3.1114 nấc vừa khít riêng (`FittedDetent`) cho màn có hàng phụ / chế độ danh sách →
/// 1.3.1191 thành cơ chế chuẩn `FittedSheetSizer` (nhớ chiều cao theo kiểu màn, đổi nấc sau khi mở xong) → **1.3.1200 sheet
/// đo trước** ở mọi chỗ mở (xem `PresentationChrome`): nhớ theo kiểu màn là nhớ chung một số cho nhiều màn khác hàng phụ /
/// khác danh sách ⇒ lần đầu mở mỗi màn vẫn co / giãn.
extension DictEntryEditSheet {
    typealias FittedDetent = FittedSheetSizer

    /// Có hàng phụ (lọc local) hoặc chế độ danh sách — bộ giữ focus ô nghĩa chỉ tự focus lại ở các màn này.
    var usesFittedDetent: Bool { accessoryRows != nil || listMode != nil }

    /// Từ 1.3.1200 (đợt 3 "hết giật sheet", anh Bửu: "tiếp tục đợt 3, làm màn Sửa từ") màn Sửa từ mở bằng **sheet đo trước**
    /// ở mọi chỗ (`.glassPremeasuredSheet`) ⇒ đo nội dung **trước** khi trình bày, trượt lên đúng chiều cao ngay lần đầu dù
    /// hàng phụ / phần riêng của danh sách / dòng báo khác nhau theo màn. Các hàng nạp sau khi mở (token, chip, nghĩa gợi ý)
    /// vốn đã cao cố định (32 / 36 / 52–56). Không còn đo + nhớ nấc riêng (`FittedSheetSizer` chỉ còn giữ **đầu dò**:
    /// sheet con phủ lên / sheet đang đóng / mở xong — `+FocusGuard`). Đường `.sheet` cũ (không còn chỗ nào dùng) ⇒ nửa màn
    /// + lớn.
    struct PresentationChrome: ViewModifier {
        @Binding var fitting: FittedSheetSizer
        let isPremeasured: Bool

        @ViewBuilder
        func body(content: Content) -> some View {
            let probed = content.background(
                FittedSheetOpeningProbe(box: fitting.probe, onAppeared: opened)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            )
            if isPremeasured {
                probed
            } else {
                probed
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }

        /// Sheet đã trình bày xong ⇒ chạy việc chờ mở xong (focus ô chữ gốc của màn Thêm). Chạy lại khi sheet con đóng — bỏ qua.
        private func opened() {
            guard fitting.isOpening else { return }
            fitting.finishOpening()
            if let action = fitting.probe.afterOpening {
                fitting.probe.afterOpening = nil
                action(false)
            }
        }
    }
}

extension FittedSheetSizer {
    static let dictEntryEditInitialHeight: CGFloat = 420

    init(list: DictEntryEditListMode?, accessory: Bool, badge: String?, isNew: Bool) {
        let mode = isNew ? "new" : (list?.addsFromSource == true ? "source" : "edit")
        let key = "Sửa từ|\(list != nil ? "list" : "dict")|\(accessory ? "accessory" : "-")|\(badge ?? "")|\(mode)"
        self.init(key: key, fallbackHeight: Self.dictEntryEditInitialHeight)
    }
}
