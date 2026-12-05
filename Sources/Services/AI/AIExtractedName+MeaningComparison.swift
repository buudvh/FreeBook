import Foundation

/// So nghĩa của name thu được với nghĩa **đang áp dụng** khi dịch — anh Bửu 2026-12-05: "Ở danh sách name của lọc name và
/// AI hãy thêm so sánh nghĩa của kết quả thu được với của vp/name cao nhất đang áp dụng. Nếu có khác nhau hãy chọn luôn",
/// mockup https://claude.ai/artifact/1Wa6YRT7dqDbyJroLRHQw3. Màn duyệt (`ReaderAINameReviewCardView`) chia ba nhóm:
/// từ mới (không có ở Name / VP nào), khác nghĩa (badge KHÁC + "· đang: <nghĩa>"), trùng nghĩa.
///
/// Luật so (anh Bửu chốt cùng ngày):
/// - Chỉ so **vế đầu** của cả hai bên — `a/b` ⇒ `a`, vì bộ dịch chỉ dùng vế đầu.
/// - Khác chữ hoa / thường **không** tính là khác ("Nguyên Môn" = "Nguyên môn"); dấu thanh vẫn tính ("Lâm Động" ≠ "Lâm Đồng").
/// - Lúc vào màn duyệt: từ mới và khác nghĩa **chọn sẵn**, trùng nghĩa bỏ chọn (`isPreselectedForReview`).
extension AIExtractedName {
    enum MeaningStatus {
        /// Chưa có trong Name / VP nào (không badge NE / VP).
        case new
        /// Đã có nhưng vế đầu nghĩa khác nghĩa đang áp dụng.
        case different
        /// Đã có, nghĩa trùng (hoặc không biết nghĩa đang áp dụng).
        case same
    }

    var meaningStatus: MeaningStatus {
        guard hasInBookNames || hasInBookVP else { return .new }
        return meaningDiffers ? .different : .same
    }

    /// Đã có trong Name / VP nhưng vế đầu nghĩa khác. Không biết nghĩa đang áp dụng (`appliedMeaning` rỗng: tin / gói cũ chưa
    /// tra lại, từ điển gốc chưa nạp) ⇒ `false` — coi như trùng, giữ cách cũ (bỏ chọn).
    var meaningDiffers: Bool {
        guard hasInBookNames || hasInBookVP, let appliedMeaning, !appliedMeaning.isEmpty else { return false }
        return Self.comparisonKey(suggestedMeaning) != Self.comparisonKey(appliedMeaning)
    }

    /// Ô tích lúc vào màn duyệt (vừa lọc / quét xong, mở lại gói tạm, ↶ Hoàn tác hàng gạch): bỏ chọn **chỉ** name trùng nghĩa.
    var isPreselectedForReview: Bool {
        meaningStatus != .same
    }

    /// Khoá so: vế đầu, chuẩn hoá Unicode (NFC — chữ dựng sẵn và chữ tổ hợp dấu coi như một), chữ thường, gộp khoảng trắng.
    static func comparisonKey(_ meaning: String) -> String {
        TranslateUtils.getFirstMeaning(of: meaning)
            .precomposedStringWithCanonicalMapping
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }
}
