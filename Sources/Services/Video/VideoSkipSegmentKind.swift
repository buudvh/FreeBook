import Foundation

/// Loại của một đoạn `timeSkip` cho công tắc "Tự bỏ qua mở đầu / kết thúc". Hợp đồng tiện ích chỉ có `{fromTime, toTime}`
/// (`VideoTimeSkip`), không nói đoạn là mở đầu hay kết thúc ⇒ suy theo **vị trí** của đoạn trong tập:
/// 1. Chưa biết độ dài tập ⇒ không rõ.
/// 2. Đoạn kết thúc trước mốc 1/3 tập ⇒ mở đầu.
/// 3. Đoạn bắt đầu từ mốc 2/3 tập trở đi ⇒ kết thúc.
/// 4. Còn lại (đoạn giữa tập, đoạn trùm qua giữa tập) ⇒ không rõ: không tự bỏ, chỉ còn nút "Bỏ qua" như cũ.
///
/// Ngưỡng là giá trị khởi điểm, chưa thử máy. Hàm thuần, không đọc trạng thái phiên.
enum VideoSkipSegmentKind: Equatable {
    case opening
    case ending

    /// `nil` = không rõ loại (không tự bỏ).
    static func classify(_ skip: VideoTimeSkip, durationSeconds: Double) -> VideoSkipSegmentKind? {
        guard durationSeconds.isFinite, durationSeconds > 0 else { return nil }
        let durationMs = durationSeconds * 1000
        if Double(skip.toMs) <= durationMs / 3 { return .opening }
        if Double(skip.fromMs) >= durationMs * 2 / 3 { return .ending }
        return nil
    }

    var title: String {
        switch self {
        case .opening: return "mở đầu"
        case .ending: return "kết thúc"
        }
    }
}
