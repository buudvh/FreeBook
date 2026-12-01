import Foundation

/// Một **gói name tạm** của "Lọc name local" (plan 2026-11-27 mục E2): danh sách đang duyệt được giữ lại khi người dùng
/// đóng màn duyệt mà chưa bấm Lưu (kể cả sau "Dừng"), hoặc khi app vào nền lúc đang duyệt. Mở lại ⇒ màn duyệt đúng trạng
/// thái đã giữ. Lưu ở `LocalNameFilterDraftStore` (mỗi truyện một file, tối đa 5 gói).
///
/// `names` giữ nguyên `AIExtractedName` của màn duyệt: chữ Hán, nghĩa (kể cả nghĩa đã sửa), nhãn loại, số lần, đang chọn,
/// cờ NE / VP — mở lại vẫn tra lại cờ NE / VP (từ điển có thể đã đổi), giữ trạng thái chọn.
///
/// Gói **tự cập nhật** theo danh sách đuôi + "Không phải name" (plan 2026-11-27-nghia-ten-tay-huyen mục 6,
/// `LocalNameFilterDraftRefresher`): `autoMeanings` nhớ nghĩa máy ghép để phân biệt với nghĩa người dùng đã tự sửa.
struct LocalNameFilterDraft: Codable, Sendable, Identifiable, Equatable {
    /// Hai công tắc "Tiền tố" / "Hậu tố" hiệu lực của một name (1.3.1187) — màn Sửa từ hiện hai viên thuốc, nút Nhật / Anh
    /// chỉ bóc phía đang bật.
    struct AffixSwitches: Equatable, Sendable {
        var prefixes: Bool
        var suffixes: Bool
    }

    /// Nghĩa máy ghép của một name + loại của nó lúc lọc (loại quyết định có ghép lại được không — người / họ tộc thì không).
    struct AutoMeaning: Codable, Sendable, Equatable {
        var meaning: String
        let kind: LocalNameFilter.Kind
        /// Ghi đè công tắc **"Nới đoán tên Latin"** cho riêng name này (màn Sửa từ của màn duyệt, 2026-11-28 — mockup N6);
        /// `nil` = theo công tắc của truyện. Trường tuỳ chọn ⇒ gói tạm cũ (chưa có trường) đọc được. Mọi lần ghép lại phải
        /// giữ giá trị này (init không có mặc định để chỗ dựng nào cũng phải chọn).
        var loosensLatin: Bool?
        /// Ghi đè **chung** của công tắc "Áp dụng tiền tố, hậu tố" (1.3.1182, một viên cho cả hai danh sách) — chỉ còn để đọc
        /// gói tạm cũ: `false` = tắt cả hai. Từ 1.3.1187 (anh Bửu: "Cho bật/tắt tiền tố hậu tố riêng") hai công tắc ghi vào
        /// `usesPrefixes` / `usesSuffixes`; gạt một viên là chuyển ghi đè cũ sang hai trường mới và xoá trường này
        /// (`setAffixes`).
        var usesAffixes: Bool?
        /// Ghi đè công tắc **"Tiền tố"** của riêng name này (màn Sửa từ, 1.3.1187); `nil` = theo `usesAffixes`, vắng nốt ⇒ bật
        /// (như lúc lọc); `false` = ghép như danh sách tiền tố rỗng. Trường tuỳ chọn ⇒ gói tạm cũ đọc được.
        var usesPrefixes: Bool?
        /// Ghi đè công tắc **"Hậu tố"** của riêng name này (1.3.1187), như `usesPrefixes`: `false` = ghép như danh sách hậu tố
        /// rỗng — không danh xưng (cả danh xưng 1 chữ / lấy từ từ điển), không bóc đuôi.
        var usesSuffixes: Bool?

        init(meaning: String, kind: LocalNameFilter.Kind, loosensLatin: Bool?, usesAffixes: Bool?) {
            self.meaning = meaning
            self.kind = kind
            self.loosensLatin = loosensLatin
            self.usesAffixes = usesAffixes
        }

        /// Công tắc "Tiền tố" hiệu lực (vắng ghi đè = bật).
        var appliesPrefixes: Bool { usesPrefixes ?? usesAffixes ?? true }
        /// Công tắc "Hậu tố" hiệu lực (vắng ghi đè = bật).
        var appliesSuffixes: Bool { usesSuffixes ?? usesAffixes ?? true }

        var affixSwitches: AffixSwitches {
            AffixSwitches(prefixes: appliesPrefixes, suffixes: appliesSuffixes)
        }

        /// Ghi hai công tắc theo trường mới; bật ⇒ `nil` (như lúc lọc) để gói tạm không mang trường thừa.
        mutating func setAffixes(prefixes: Bool, suffixes: Bool) {
            usesAffixes = nil
            usesPrefixes = prefixes ? nil : false
            usesSuffixes = suffixes ? nil : false
        }

        /// Bản sao mang nghĩa (và loại) mới, **giữ mọi ghi đè** của name — mọi lần ghép lại dùng hàm này thay cho dựng mới.
        func replacing(meaning: String, kind: LocalNameFilter.Kind? = nil) -> AutoMeaning {
            var copy = AutoMeaning(meaning: meaning, kind: kind ?? self.kind, loosensLatin: loosensLatin,
                                   usesAffixes: usesAffixes)
            copy.usesPrefixes = usesPrefixes
            copy.usesSuffixes = usesSuffixes
            return copy
        }
    }

    /// Cố định suốt đời gói: mở lại rồi đóng chưa Lưu ⇒ ghi đè đúng gói này, không tạo gói mới.
    let id: UUID
    /// Lúc lọc xong — không đổi khi gói được ghi lại. Gói có từ trước khi có Lịch sử lọc lấy giờ này làm giờ của mục được
    /// tạo cho nó (`LocalNameFilterHistoryEntry(draft:)`).
    let filteredAt: Date
    /// Lần ghi gần nhất — gói ghi lâu nhất bị bỏ khi quá `LocalNameFilterDraftStore.maxDraftsPerBook`.
    var savedAt: Date
    /// Mô tả phạm vi đã đọc: "chương 1–50" (chương liền nhau) hoặc "193 chương" (`scopeLabel(chapterNumbers:)`).
    let scopeLabel: String
    /// Số chương đã đọc trong lượt lọc.
    let chapterCount: Int
    var names: [AIExtractedName]
    /// Chữ Hán ⇒ nghĩa máy ghép (lúc lọc, hoặc lần tự cập nhật trước). Nghĩa đang có khác nghĩa máy ghép ⇒ người dùng đã tự
    /// sửa ⇒ giữ nguyên. `nil` = gói của bản trước (chưa có trường này) ⇒ không ghép lại nghĩa, chỉ bỏ name "Không phải name".
    var autoMeanings: [String: AutoMeaning]?
    /// Dấu danh sách đuôi + công tắc Latin / nới của lần ghép nghĩa gần nhất (`LocalNameFilterMeaningComposer.signature`): trùng
    /// dấu hiện tại ⇒ bộ cập nhật gói không ghép lại. `nil` ⇒ chưa biết ⇒ ghép lại một lần rồi ghi dấu.
    var meaningSignature: String? = nil

    var selectedCount: Int {
        names.reduce(0) { $0 + ($1.isSelected ? 1 : 0) }
    }

    /// Phạm vi đã đọc theo **số chương hiển thị** (`AINameScanChapter.number`), đúng thứ tự đọc: một chương ⇒ "chương 7";
    /// liền nhau ⇒ "chương 1–50"; có chỗ hở (chỉ chương đã tải mới được đọc) ⇒ "193 chương". Rỗng ⇒ "0 chương".
    static func scopeLabel(chapterNumbers: [Int]) -> String {
        guard let first = chapterNumbers.first, let last = chapterNumbers.last else { return "0 chương" }
        if chapterNumbers.count == 1 { return "chương \(first)" }
        let isContiguous = last >= first && last - first + 1 == chapterNumbers.count
        return isContiguous ? "chương \(first)–\(last)" : "\(chapterNumbers.count) chương"
    }
}
