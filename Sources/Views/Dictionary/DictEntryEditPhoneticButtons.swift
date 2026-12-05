import SwiftUI

/// Phiên âm tên **Nhật / Anh** của phần chữ đang chọn ở màn Sửa từ chế độ từ điển (1.3.1181, anh Bửu: "Thêm 2 dịch sang
/// phiên âm nhật/anh trong sửa từ"; mockup duyệt 2026-12-01). Nhật = bảng tên Nhật, Anh = mô hình đoán tên Latin
/// (`LocalNameFilterPhonetic`). Có ở mọi màn Sửa từ kiểu từ điển (VP / Name, duyệt name AI và lọc local, Pronouns); chế độ
/// danh sách (Hậu tố, Tiền tố, Họ…) không có.
///
/// Từ 2026-12-05 hai nút là [Nhật][Anh] **dính sau [QT]** của cụm nút dịch `MeaningTranslateButtonRow` (cùng icon app,
/// badge vàng — anh Bửu: "cho nút đoán nhật anh thành 1 thành phần như các nút dịch ext", "Nút nhật/anh sau QT thôi nha";
/// mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX kiểu A). Trước đó là cụm chữ "Nhật | Anh" riêng cuối hàng
/// aa…AA. File này chỉ còn phần phiên âm + nguồn tiền tố / hậu tố; tên `…Buttons` giữ để các chỗ đặt `AffixSource`
/// (duyệt name AI, Lọc name local) không phải sửa. Phần chọn không có chữ Hán ⇒ hai nút mờ (kiểm ở cụm nút dịch).
enum DictEntryEditPhoneticButtons {
    enum Kind: Hashable, Sendable {
        case japanese, english

        var title: String { self == .japanese ? "Nhật" : "Anh" }
        var noun: String { self == .japanese ? "phiên âm Nhật" : "phiên âm Anh" }
    }

    /// Nguồn tiền tố / hậu tố cần bóc trước khi phiên âm (1.3.1187): màn duyệt Lọc name local đặt qua
    /// `.environment(\.dictEntryPhoneticAffixes, …)`; nơi khác không đặt ⇒ phiên cả phần chọn như cũ. Hỏi **lúc bấm** — công
    /// tắc "Tiền tố" / "Hậu tố" và danh sách có thể đổi trong lúc màn Sửa từ đang mở; trả `nil` = không bóc gì.
    struct AffixSource {
        let resolve: () -> LocalNameFilterPhonetic.Affixes?

        fileprivate struct EnvironmentKeyType: EnvironmentKey {
            static let defaultValue: AffixSource? = nil
        }
    }

    /// Phiên âm `source` (đã cắt khoảng trắng hai đầu): `nil` = không phiên được; ném lỗi khi không nạp được mô hình đoán
    /// tên Latin (phiên âm Anh). Bóc tiền tố / hậu tố theo `affixes` rồi gắn lại nghĩa như trước.
    static func transliterate(
        _ source: String,
        kind: Kind,
        affixes: LocalNameFilterPhonetic.Affixes?
    ) async throws -> String? {
        let result: String?
        switch kind {
        case .japanese:
            result = await Task.detached(priority: .userInitiated) {
                LocalNameFilterPhonetic.japanese(source, affixes: affixes)
            }.value
        case .english:
            result = try await LocalNameFilterPhonetic.english(source, affixes: affixes)
        }
        if let result {
            let split = LocalNameFilterPhonetic.split(source, affixes: affixes)
            let coreNote = split.isAffixed ? " (lõi \(split.core))" : ""
            AppLogger.shared.log("🔤 [DictEdit] \(kind.noun.capitalized) \(source)\(coreNote) ⇒ \(result)")
        }
        return result
    }
}

extension EnvironmentValues {
    var dictEntryPhoneticAffixes: DictEntryEditPhoneticButtons.AffixSource? {
        get { self[DictEntryEditPhoneticButtons.AffixSource.EnvironmentKeyType.self] }
        set { self[DictEntryEditPhoneticButtons.AffixSource.EnvironmentKeyType.self] = newValue }
    }
}

