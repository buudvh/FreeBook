import Foundation

/// Đợt 8 — hướng A của `glued()` trong `lacpipe.py` (anh Bửu 2026-11-29: "Tự quyết định đi, thử python hết lấy kq tốt nhất rồi
/// tích hợp vào app"). Luật `glued_fragment` bỏ cả cụm khi trong cụm có một thực thể mạnh ≥ 3 lần cụm, nên làm mất tên thật
/// kiểu "tên + danh từ chung" ở các truyện khác (史莱克监察团, 星罗皇家学院, 德维尔图书馆 — đo 11 truyện ở chế độ "chỉ model").
/// Hai miễn trừ, đúng thứ tự Python:
/// - A1 (ngay trong `isGlued`): thực thể bên trong chính là khoá ≥ 2 chữ của danh sách hậu tố người dùng (mọi loại) hoặc hậu tố
///   Nhân danh, đứng **cuối** cụm sau ≥ 2 chữ ⇒ tên + danh xưng (海鲨|斗罗, 火凤|斗罗).
/// - A2 (`isNameWithPlaceNoun`): thực thể đứng **đầu** cụm, cụm LAC xếp Địa danh / Tổ chức, phần sau 2–4 chữ kết thúc bằng một chữ
///   đuôi dò 1 chữ hoặc 团 队 营 店 行, không có hư từ phía LAC / chữ số / 第 / lượng từ / chữ chỉ định, và không phải từ kiểu
///   động từ (LAC gán ≥ 5 lần, ≥ 60 % nhãn `VERBISH`) ⇒ tên + danh từ chỉ nơi chốn / tổ chức (星罗|皇家学院, 史莱克|内院).
///
/// Python 11 truyện (danh sách hậu tố / tiền tố của anh): thêm 22 hàng (~18 tên thật, 4 lưng chừng như 中宫阵旗), không bỏ hàng
/// nào. Bản nới hơn (không đòi chữ đuôi, không chặn số / lượng từ) kéo về rác 原斗罗, 北大陆诸国, 郑氏武馆真传弟子宅院 — đã bỏ.
extension LocalNameFilterLACPipeline {
    /// A2. `rest` = cụm bỏ thực thể đứng đầu.
    func isNameWithPlaceNoun(_ word: Word, rest: Word, merged: [Word: Tally]) -> Bool {
        guard Rules.glueKeepRestLengths.contains(rest.count),
              let dominant = merged[word]?.dominant, dominant == .place || dominant == .organization else { return false }
        guard setup.lacSuffixChars.contains(rest.last) || Rules.glueKeepTailScalars.contains(rest.last) else { return false }
        for scalar in rest.scalars
        where setup.charTables.has(scalar: scalar, .lacFunction) || Rules.glueKeepBadScalars.contains(scalar) {
            return false
        }
        return !isVerbishRest(rest)
    }

    /// `_verbish_rest(x)`: từ thường VP mà LAC gán (mọi nhãn, đếm thô) ≥ 5 lần, ≥ 60 % nhãn kiểu động từ.
    private func isVerbishRest(_ rest: Word) -> Bool {
        guard dictionaries.status(word: rest) == .common else { return false }
        let total = Int(counts.entities[rest]?.tally.total ?? 0) + Int(counts.others[rest] ?? 0)
        guard total >= Rules.glueKeepVerbishMinTagged else { return false }
        return Double(counts.verbish[rest] ?? 0) >= Rules.verbHeadVerbishRatio * Double(total)
    }
}
