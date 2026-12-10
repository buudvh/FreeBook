import Foundation

/// Đại diện cho một tên riêng được AI trích xuất từ văn bản chương truyện.
public struct AIExtractedName: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    /// Tên gốc Hán tự tiếng Trung (ví dụ: 萧炎, 乌坦城)
    public var original: String
    /// Nghĩa đề xuất (Phiên âm Hán-Việt hoặc nghĩa dịch, ví dụ: Tiêu Viêm, Ô Thản Thành)
    public var suggestedMeaning: String
    /// Phân loại (Nhân vật, Địa danh, Tông môn, Công pháp, Bảo vật, Khác)
    public var category: String
    /// Số lần xuất hiện trong văn bản quét
    public var occurrenceCount: Int
    /// Trạng thái checkbox được chọn để lưu vào từ điển truyện
    public var isSelected: Bool
    /// Đã tồn tại trong từ điển Name riêng (Names.txt) của truyện
    public var hasInBookNames: Bool
    /// Đã tồn tại trong từ điển VietPhrase riêng (VietPhrase.txt) của truyện
    public var hasInBookVP: Bool
    /// Nghĩa do **máy đoán** (Lọc name local, công tắc "Ưu tiên tên Latin": tên phiên âm không có trong từ điển ⇒ mô hình
    /// đoán chữ Latin, vd 伽罗斯 ⇒ Garos) — màn duyệt gắn nhãn "đoán"; sửa nghĩa thì bỏ cờ. Luồng AI luôn `false`.
    public var isGuessedMeaning: Bool
    /// Lọc name local (1.3.1181, anh Bửu: "bỏ khỏi lần này … sửa thành gạch bỏ và hoàn tác như bên AI"): hàng đã **gạch** ở
    /// màn duyệt và lý do — gạch thì bỏ chọn, không lưu / xuất, ↶ Hoàn tác bỏ gạch (gỡ khỏi "Không phải name" nếu đã thêm).
    /// `nil` = không gạch. Gói tạm nhớ theo `names`. Luồng AI giữ cách gạch theo khoá của tin nguồn (`struckNameKeys`).
    public var localStrike: LocalStrike?
    /// Vế đầu nghĩa **đang áp dụng** khi dịch, lấy ở lớp cao nhất có name này: Name riêng › Name Chung › Name gốc › VP riêng
    /// › VP Chung › VP gốc (`AIBookDataInspector.decorateExtractedNames`, anh Bửu 2026-12-05). `nil` = từ mới, hoặc tin /
    /// gói cũ chưa tra lại; `""` = có trong từ điển gốc nhưng không đọc được nghĩa. Đổi khoá ⇒ về `nil` cùng hai cờ NE / VP.
    /// So nghĩa ở `AIExtractedName+MeaningComparison`.
    public var appliedMeaning: String?
    /// "Name từ tiện ích" (plan 2026-12-10): luật lọc dòng đã loại hàng này (`NameSourceFilterRule.rawValue`). Đi cùng
    /// `localStrike == .autoFiltered` khi đang gạch; còn giá trị mà không gạch = anh đã ↶ phục hồi — đổi luật không gạch lại
    /// (`NameSourceLineFilter.reapply`). Luồng khác luôn `nil`.
    public var autoFilterReason: String?

    /// Lý do gạch một hàng ở màn duyệt Lọc name local.
    public enum LocalStrike: String, Codable, Sendable {
        /// "Bỏ khỏi lần này".
        case skipped
        /// "Không phải name · riêng truyện" — đã thêm vào danh sách riêng của truyện.
        case blockedBook
        /// "Không phải name · mọi truyện" — đã thêm vào danh sách chung.
        case blockedCommon
        /// "Name từ tiện ích": luật lọc dòng loại hàng (`autoFilterReason`); ↶ chỉ bỏ gạch, không đụng danh sách nào.
        case autoFiltered
    }

    public init(
        id: UUID = UUID(),
        original: String,
        suggestedMeaning: String,
        category: String = "Nhân vật",
        occurrenceCount: Int = 1,
        isSelected: Bool = true,
        hasInBookNames: Bool = false,
        hasInBookVP: Bool = false,
        isGuessedMeaning: Bool = false,
        localStrike: LocalStrike? = nil,
        appliedMeaning: String? = nil,
        autoFilterReason: String? = nil
    ) {
        self.id = id
        self.original = original
        self.suggestedMeaning = suggestedMeaning
        self.category = category
        self.occurrenceCount = occurrenceCount
        self.isSelected = isSelected
        self.hasInBookNames = hasInBookNames
        self.hasInBookVP = hasInBookVP
        self.isGuessedMeaning = isGuessedMeaning
        self.localStrike = localStrike
        self.appliedMeaning = appliedMeaning
        self.autoFilterReason = autoFilterReason
    }

    enum CodingKeys: String, CodingKey {
        case id, original, suggestedMeaning, category, occurrenceCount, isSelected
        case hasInBookNames, hasInBookVP, isGuessedMeaning, localStrike, appliedMeaning, autoFilterReason
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.original = try container.decodeIfPresent(String.self, forKey: .original) ?? ""
        self.suggestedMeaning = try container.decodeIfPresent(String.self, forKey: .suggestedMeaning) ?? ""
        self.category = try container.decodeIfPresent(String.self, forKey: .category) ?? "Nhân vật"
        self.occurrenceCount = try container.decodeIfPresent(Int.self, forKey: .occurrenceCount) ?? 1
        self.isSelected = try container.decodeIfPresent(Bool.self, forKey: .isSelected) ?? true
        self.hasInBookNames = try container.decodeIfPresent(Bool.self, forKey: .hasInBookNames) ?? false
        self.hasInBookVP = try container.decodeIfPresent(Bool.self, forKey: .hasInBookVP) ?? false
        self.isGuessedMeaning = try container.decodeIfPresent(Bool.self, forKey: .isGuessedMeaning) ?? false
        // Giá trị lạ (bản sau thêm lý do mới) ⇒ coi như không gạch, không làm hỏng cả gói.
        self.localStrike = (try? container.decodeIfPresent(LocalStrike.self, forKey: .localStrike)) ?? nil
        self.appliedMeaning = try container.decodeIfPresent(String.self, forKey: .appliedMeaning)
        self.autoFilterReason = try container.decodeIfPresent(String.self, forKey: .autoFilterReason)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(original, forKey: .original)
        try container.encode(suggestedMeaning, forKey: .suggestedMeaning)
        try container.encode(category, forKey: .category)
        try container.encode(occurrenceCount, forKey: .occurrenceCount)
        try container.encode(isSelected, forKey: .isSelected)
        try container.encode(hasInBookNames, forKey: .hasInBookNames)
        try container.encode(hasInBookVP, forKey: .hasInBookVP)
        // Chỉ ghi khi bật: tin nhắn AI cũ / gói tạm không phình thêm trường luôn `false`.
        if isGuessedMeaning { try container.encode(true, forKey: .isGuessedMeaning) }
        try container.encodeIfPresent(localStrike, forKey: .localStrike)
        try container.encodeIfPresent(appliedMeaning, forKey: .appliedMeaning)
        try container.encodeIfPresent(autoFilterReason, forKey: .autoFilterReason)
    }
}
