import Foundation

/// Hằng số đợt 8 (2026-11-29, `lacpipe.py` › "đợt 8" + "Hướng A") và đợt 11 — tách khỏi `LocalNameFilterRules.swift` để file
/// gốc giữ dưới 400 dòng. Luật dùng chúng: R2 ở `LocalNameFilterJunkRules.contextReason`, A2 ở
/// `LocalNameFilterLACPipeline+GlueKeep`, R6 ở `LocalNameFilterJunkRules.reason`.
extension LocalNameFilterRules {
    /// R2: 第 (U+7B2C) — địa danh / tổ chức mở đầu bằng 第 + chữ số (第九魂技) là số thứ tự, không phải name.
    static let ordinalScalar: UInt32 = 0x7B2C
    /// A2: phần sau thực thể dài 2–4 chữ.
    static let glueKeepRestLengths = 2...4
    /// A2: chữ cuối phần sau được nhận thêm ngoài chữ đuôi dò 1 chữ (史莱克监察团, 星罗战队, 星罗大营, 史莱克城饭店).
    static var glueKeepTailScalars: Set<UInt32> { LocalNameFilterCharTables.current.scalars(.glueKeepTail) }
    /// A2 (`A2_BAD`, 26 chữ): phần sau có chữ số / 第 / lượng từ / chữ chỉ định ⇒ không miễn (东城区第一大帮派, 北大陆诸国).
    static var glueKeepBadScalars: Set<UInt32> { LocalNameFilterCharTables.current.scalars(.glueKeepBad) }
    /// A2: phần sau LAC gán ≥ 5 lần mà ≥ 60 % nhãn kiểu động từ ⇒ không miễn.
    static let glueKeepVerbishMinTagged = 5
    /// R6 (đợt 11): name chưa có dài hơn một cụm của bộ "Cụm chung ở đầu hoặc cuối" (gốc: 宗门) mà mở đầu / kết thúc bằng
    /// cụm đó là cụm chung.
    static var sectGenericWords: [LocalNameFilterWord] { LocalNameFilterCharTables.current.words(.sectGeneric) }
}

extension LocalNameFilterRules.Reason {
    /// Đợt 8 (R1): hai chữ cuối lặp lại hai chữ ngay trước (天魂帝国帝国).
    static let repeatTail = "repeat_tail"
    /// Đợt 8 (R2): không phải tên người, mở đầu bằng 第 + chữ số (第九魂技).
    static let ordinalHead = "ordinal_head"
    /// Đợt 11 (R6): mở đầu / kết thúc bằng 宗门 (宗门藏器阁, 州城大宗门, 麾下宗门).
    static let sectGeneric = "sect_generic"
}
