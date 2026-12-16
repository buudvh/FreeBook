import SwiftUI

/// Phiên âm tên **Nhật / Anh** của phần chữ đang chọn (1.3.1181, anh Bửu: "Thêm 2 dịch sang phiên âm nhật/anh trong sửa
/// từ"; mockup duyệt 2026-12-01). Nhật = bảng tên Nhật, Anh = từ điển của truyện › vai tên / họ › mô hình đoán tên Latin
/// (`LocalNameFilterPhonetic.english`, từ 2026-12-16).
///
/// Từ 2026-12-05 hai nút là cụm [Nhật][Anh] **ngay sau [QT]** của cụm nút dịch `MeaningTranslateButtonRow` (icon riêng 名
/// viền vàng, badge vàng — mockup https://claude.ai/artifact/24mDqWGaNdV3azNwJ2DYFX kiểu B, anh Bửu chọn; "Cho tất cả (kể
/// cả màn dịch) đều có đoán nhật anh luôn"): có ở panel Dịch (Reader + truyện tranh) và **mọi** màn Sửa từ có ô nghĩa, cả
/// chế độ danh sách. Trước đó là cụm chữ "Nhật | Anh" riêng cuối hàng aa…AA, chỉ ở màn Sửa từ chế độ từ điển. File này
/// chỉ còn phần phiên âm + nguồn tiền tố / hậu tố; tên `…Buttons` giữ để các chỗ đặt `AffixSource` (duyệt name AI, Lọc name
/// local) không phải sửa. Phần chọn không có chữ Hán ⇒ hai nút mờ (kiểm ở cụm nút dịch).
enum DictEntryEditPhoneticButtons {
    enum Kind: Hashable, Sendable {
        case japanese, english

        var title: String { self == .japanese ? "Nhật" : "Anh" }
        var noun: String { self == .japanese ? "phiên âm Nhật" : "phiên âm Anh" }
    }

    /// Nguồn tiền tố / hậu tố cần bóc trước khi phiên âm (1.3.1187) — từ 1.3.1245 cả trước khi dịch QT / EN / VI của cụm nút
    /// dịch (`MeaningTranslateButtonRow`): màn duyệt Lọc name local đặt qua `.environment(\.dictEntryPhoneticAffixes, …)`;
    /// nơi khác (panel Dịch, màn Sửa từ khác) không đặt ⇒ dịch / phiên cả phần chọn. Hỏi **lúc bấm** — công
    /// tắc "Tiền tố" / "Hậu tố" và danh sách có thể đổi trong lúc màn Sửa từ đang mở; trả `nil` = không bóc gì.
    struct AffixSource {
        let resolve: () -> LocalNameFilterPhonetic.Affixes?

        fileprivate struct EnvironmentKeyType: EnvironmentKey {
            static let defaultValue: AffixSource? = nil
        }
    }

    /// Phiên âm `source` (đã cắt khoảng trắng hai đầu): `nil` = không phiên được; ném lỗi khi không nạp / tải được dữ liệu
    /// (bảng tên Nhật — tải lần đầu từ 1.3.1256 —, mô hình đoán tên Latin). Bóc tiền tố / hậu tố theo `affixes` rồi gắn lại
    /// nghĩa như trước. `bookId` = truyện có từ điển riêng để nút Anh tra trước (`nil` = chỉ từ điển chung).
    static func transliterate(
        _ source: String,
        kind: Kind,
        affixes: LocalNameFilterPhonetic.Affixes?,
        bookId: String?
    ) async throws -> String? {
        let result: String?
        switch kind {
        case .japanese:
            result = try await LocalNameFilterPhonetic.japanese(source, affixes: affixes)
        case .english:
            result = try await LocalNameFilterPhonetic.english(source, affixes: affixes, bookId: bookId)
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

