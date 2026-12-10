import Foundation

/// Phần **hậu tố / tiền tố** của màn duyệt luồng Lọc name local (plan 2026-11-27-nghia-ten-tay-huyen mục 7,
/// 2026-11-27-phan-loai-name L10 / L11): biết truyện + nghĩa máy ghép của từng name (`LocalNameFilterDraft.AutoMeaning`) để
/// - màn Sửa từ biết name nào có hàng "Tiền tố" / "Hậu tố" (`LocalNameFilterSuffixQuickRow`) và loại gợi ý cho mục mới
///   (`affixKind`) — mọi loại name trừ họ tộc;
/// - ghép lại nghĩa **ngay** sau khi thêm / sửa một hậu tố / tiền tố (`recompose`): name ghép lại được
///   (`LocalNameFilterMeaningComposer.canRecompose` — tên người, địa danh, tổ chức, thuật ngữ; không họ tộc) kết thúc bằng
///   hậu tố / mở đầu bằng tiền tố đó (còn ≥ 1 chữ phía bên kia), nghĩa vẫn do máy ghép — bằng đúng bộ ghép nghĩa của bộ lọc
///   với danh sách hậu tố + tiền tố hiện tại + công tắc "Ưu tiên tên Latin" của truyện.
///
/// - bật / tắt **"Nới đoán tên Latin" cho riêng một name** (`changeLoose`, 2026-11-28 — mockup khung N6): ghi đè nằm trong
///   nghĩa máy ghép của gói tạm (`AutoMeaning.loosensLatin`), mọi lượt ghép lại sau đó giữ ghi đè.
/// - **đổi Phân loại** của một name trong lượt duyệt (`changeKind`, 2026-11-28 — mockup
///   https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung M2, hợp đồng lõi mục 7): nghĩa máy ghép + loại của gói tạm theo
///   nhóm mới, ghép lại nghĩa khi người dùng chưa sửa tay; nhóm lúc lọc nhớ trong bộ nhớ (`originalCategory`), không lưu.
///
/// `LocalNameFilterSession` tạo khi vào màn duyệt (lọc xong / mở gói); nghĩa máy ghép đổi thì báo lại session (`onChange`)
/// để gói tạm mang bản mới. `public` chỉ vì `ReaderAINameReviewSheet` (kiểu `public`) nhận nó ở init.
///
/// Chỉ dùng trên main: `suffixKind` gọi lúc dựng màn Sửa từ, `recompose` cô lập `@MainActor` (ghi `autoMeanings`). Lớp
/// không gắn `@MainActor` cả lớp vì nội dung `.sheet` của SDK cũ không chắc chạy trong ngữ cảnh main-actor.
public final class LocalNameFilterReviewSuffixContext {
    /// Một name đổi nghĩa sau khi ghép lại.
    struct Change {
        let old: String
        let new: String
        let isGuessed: Bool
    }

    let bookId: String
    private(set) var autoMeanings: [String: LocalNameFilterDraft.AutoMeaning]?
    private let onChange: ([String: LocalNameFilterDraft.AutoMeaning]) -> Void
    /// Lượt ghép lại trước (`enqueueRecompose`, `changeKind`): lượt sau chờ nó xong — cả bước áp lên màn — rồi mới đọc danh
    /// sách.
    private var queue: Task<Void, Never>?
    /// Nhóm lúc lọc của name đã đổi Phân loại trong lượt duyệt này (khoá = chữ Hán) — chỉ bộ nhớ, đóng màn duyệt là mất.
    private var originalCategories: [String: LocalNameFilter.Category] = [:]

    init(
        bookId: String,
        autoMeanings: [String: LocalNameFilterDraft.AutoMeaning]?,
        onChange: @escaping ([String: LocalNameFilterDraft.AutoMeaning]) -> Void
    ) {
        self.bookId = bookId
        self.autoMeanings = autoMeanings
        self.onChange = onChange
    }

    /// Loại gợi ý khi thêm hậu tố / tiền tố từ name này = nhóm **đang hiện** của name (nhãn badge — đổi ngay khi người dùng
    /// đổi Phân loại, trước khi `changeKind` kịp ghi gói tạm; tên người ⇒ Nhân danh); `nil` = họ tộc hoặc nhãn ngoài bốn nhóm
    /// (không có hàng "Phân loại" / "Tiền tố" / "Hậu tố").
    func affixKind(for item: AIExtractedName) -> LocalNameFilter.SuffixKind? {
        // Họ tộc (萧家) không bao giờ ghép lại (`canRecompose`) ⇒ không có hàng; nhãn của nó trùng "Tổ chức" nên phải hỏi
        // loại lúc lọc.
        if autoMeanings?[item.original]?.kind == .family { return nil }
        switch item.category {
        case LocalNameFilter.Category.person.label: return .person
        case LocalNameFilter.Category.place.label: return .place
        case LocalNameFilter.Category.organization.label: return .sect
        case LocalNameFilter.Category.term.label: return .term
        default: return nil
        }
    }

    /// Nhóm lúc lọc của name nếu lượt duyệt này đã đổi Phân loại của nó (hàng "Phân loại" ghi "Lúc lọc: …").
    func originalCategory(of term: String) -> LocalNameFilter.Category? {
        originalCategories[term]
    }

    /// Ghi nhớ nhóm lúc lọc **trước** lần đổi đầu tiên (lần sau giữ giá trị cũ). Gọi đồng bộ từ màn duyệt để hàng "Phân loại"
    /// vẽ lại ngay đã có nhãn.
    func rememberOriginalCategory(_ category: LocalNameFilter.Category?, of term: String) {
        guard let category, originalCategories[term] == nil else { return }
        originalCategories[term] = category
    }

    /// Xếp hàng một lượt ghép lại sau khi lưu hậu tố / tiền tố: các lượt chạy **lần lượt** (lưu hai mục liền nhau, nhất là
    /// lúc mô hình Latin đang tải lần đầu, không còn chồng nhau); mỗi lượt chờ lượt trước áp xong lên màn rồi mới đọc danh
    /// sách (`currentNames`) ⇒ name vừa đổi ở lượt trước được ghép tiếp theo mục mới. `affixes` theo thứ tự: khoá vừa lưu
    /// rồi khoá cũ khi đổi chữ — khoá sau bỏ qua name khoá trước đã đổi. `apply` nhận thay đổi gộp của cả lượt.
    @MainActor
    func enqueueRecompose(
        affixes: [String],
        flavor: LocalNameFilterAffixListFlavor,
        currentNames: @escaping @MainActor () -> [AIExtractedName],
        apply: @escaping @MainActor ([UUID: Change]) -> Void
    ) {
        let previous = queue
        queue = Task { @MainActor [weak self] in
            await previous?.value
            guard let self else { return }
            let names = currentNames()
            var changes: [UUID: Change] = [:]
            for affix in affixes {
                let more = await self.recompose(names, affix: affix, flavor: flavor)
                changes.merge(more) { first, _ in first }
            }
            apply(changes)
        }
    }

    /// Ghép lại nghĩa các name kết thúc bằng hậu tố / mở đầu bằng tiền tố `affix` (xem doc của type). Trả thay đổi theo `id`
    /// của name — màn duyệt chỉ áp cho name mà nghĩa lúc đó vẫn là `old` (người dùng chưa sửa trong lúc chờ). Gói cũ chưa có
    /// nghĩa máy ghép, bật Latin mà thiếu mô hình, VietPhrase chưa nạp ⇒ không đổi gì.
    @MainActor
    func recompose(_ names: [AIExtractedName], affix: String, flavor: LocalNameFilterAffixListFlavor) async -> [UUID: Change] {
        guard var auto = autoMeanings, !affix.isEmpty else { return [:] }
        // Name tắt công tắc của đúng danh sách này ("Tiền tố" / "Hậu tố") không phụ thuộc danh sách đó ⇒ bỏ qua.
        let candidates: [(id: UUID, term: String, entry: LocalNameFilterDraft.AutoMeaning, old: String)] =
            names.compactMap { item in
                guard let entry = auto[item.original], LocalNameFilterMeaningComposer.canRecompose(entry.kind),
                      flavor == .prefix ? entry.appliesPrefixes : entry.appliesSuffixes,
                      item.suggestedMeaning == entry.meaning,
                      flavor.remainder(of: item.original, removing: affix) != nil else { return nil }
                return (item.id, item.original, entry, item.suggestedMeaning)
            }
        guard !candidates.isEmpty else { return [:] }

        // Nghĩa máy ghép lần trước đi kèm: tên người giữ danh xưng 1 chữ đã dùng ("Lâm ca") như gói tạm tự cập nhật. Name có
        // ghi đè "Nới đoán tên Latin" / công tắc danh sách kia riêng ghép theo ghi đè.
        let terms = candidates.map { Term(term: $0.term, previous: $0.old, entry: $0.entry) }
        guard let rebuilt = await composeMeanings(terms, reason: "thêm \(flavor.lowercasedNoun)") else { return [:] }

        var changes: [UUID: Change] = [:]
        for candidate in candidates {
            // Chỉ khi nghĩa đổi thật: nghĩa giữ nguyên thì không đụng cờ "đoán" (người dùng bấm Cập nhật để xác nhận đã bỏ
            // cờ — so cờ ở đây sẽ bật lại nhãn và đếm dư vào toast).
            guard let built = rebuilt[candidate.term], built.meaning != candidate.old else { continue }
            changes[candidate.id] = Change(old: candidate.old, new: built.meaning, isGuessed: built.isGuessed)
            auto[candidate.term] = candidate.entry.replacing(meaning: built.meaning)
        }
        if !changes.isEmpty {
            // Chỉ gộp khoá vừa đổi vào bản hiện tại (bản chụp `auto` có từ trước các `await`).
            var current = autoMeanings ?? [:]
            for candidate in candidates where changes[candidate.id] != nil {
                current[candidate.term] = auto[candidate.term]
            }
            autoMeanings = current
            onChange(current)
            AppLogger.shared.log("🔎 [LọcName] Thêm / sửa \(flavor.lowercasedNoun) \(affix) ⇒ ghép lại \(changes.count) name "
                + "ở màn duyệt")
        }
        return changes
    }

    /// Đổi **Phân loại** của một name (hàng "Phân loại" ở màn Sửa từ; hợp đồng lõi mục 7): xếp vào **cùng hàng đợi** với
    /// `enqueueRecompose` (vừa đổi loại vừa thêm hậu tố không chồng lượt). Màn duyệt đã đổi nhãn badge trước khi gọi.
    /// - Ghi `autoMeanings[term]` = nghĩa máy ghép theo **loại mới** (ghép không được ⇒ giữ nghĩa cũ) + loại mới, báo session
    ///   (`onChange`) ⇒ gói tạm nhớ loại mới, gói tạm tự cập nhật ghép theo loại mới.
    /// - Chỉ khi nghĩa đang hiện **vẫn là nghĩa máy** (chưa sửa tay) và nghĩa mới khác thật ⇒ `apply` một `Change` để màn duyệt
    ///   đổi nghĩa + cờ "đoán".
    /// Gói cũ không có nghĩa máy ghép (`autoMeanings == nil`) hoặc name không có trong đó ⇒ không làm gì (chỉ đổi nhãn).
    @MainActor
    func changeKind(
        of term: String,
        itemId: UUID,
        to kind: LocalNameFilter.Kind,
        currentNames: @escaping @MainActor () -> [AIExtractedName],
        apply: @escaping @MainActor (Change) -> Void
    ) {
        let previous = queue
        queue = Task { @MainActor [weak self] in
            await previous?.value
            guard let self, let entry = self.autoMeanings?[term], entry.kind != kind else { return }
            var machineMeaning = entry.meaning
            var change: Change?
            if LocalNameFilterMeaningComposer.canRecompose(kind),
               let built = await self.composeMeanings(
                   [Term(term: term, previous: entry.meaning, entry: entry, kind: kind)],
                   reason: "đổi phân loại"
               )?[term] {
                machineMeaning = built.meaning
                if let item = currentNames().first(where: { $0.id == itemId }),
                   item.suggestedMeaning == entry.meaning, built.meaning != item.suggestedMeaning {
                    change = Change(old: item.suggestedMeaning, new: built.meaning, isGuessed: built.isGuessed)
                }
            }
            // Gộp vào bản hiện tại (các `await` ở trên có thể đã để lượt khác ghi `autoMeanings`).
            var current = self.autoMeanings ?? [:]
            current[term] = (self.autoMeanings?[term] ?? entry).replacing(meaning: machineMeaning, kind: kind)
            self.autoMeanings = current
            self.onChange(current)
            AppLogger.shared.log("🔎 [LọcName] Đổi phân loại \(term) ⇒ \(kind.label)"
                + (change == nil ? "" : ", ghép lại nghĩa ở màn duyệt"))
            if let change { apply(change) }
        }
    }

    /// Công tắc **"Nới đoán tên Latin" của riêng name** ở màn Sửa từ (2026-11-28, mockup
    /// https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung N6): ghi đè của name, chưa có ⇒ công tắc của truyện (= công
    /// tắc của lượt lọc / lần ghép gần nhất của gói tạm). `nil` = không có hàng: gói cũ chưa có nghĩa máy ghép, name không
    /// có trong đó, hoặc loại không ghép lại được (họ tộc).
    func loosensLatin(of term: String) -> Bool? {
        guard let entry = autoMeanings?[term], LocalNameFilterMeaningComposer.canRecompose(entry.kind) else { return nil }
        return entry.loosensLatin ?? LocalNameFilterLatinPreferenceStore.loosensLatin(bookId: bookId)
    }

    /// Kết quả một lần bật / tắt "Nới" của một name.
    enum LooseOutcome {
        /// Nghĩa máy ghép đổi ⇒ màn duyệt áp lên hàng (kể cả nghĩa đã sửa tay — người dùng chủ động ghép lại name này).
        case changed(Change)
        /// Ghép lại ra đúng nghĩa cũ (công tắc không ảnh hưởng name này).
        case unchanged
        /// Không ghép được (thiếu mô hình đoán tên Latin, VietPhrase chưa nạp) — đã log.
        case failed
    }

    /// Bật / tắt "Nới" **chỉ cho name `term`** (anh Bửu chọn — không đụng name khác): ghi ghi đè vào nghĩa máy ghép ngay (gói
    /// tạm nhớ, mở lại màn Sửa từ thấy đúng trạng thái dù lượt ghép chưa xong), rồi xếp vào **cùng hàng đợi** với
    /// `enqueueRecompose` / `changeKind` một lượt ghép lại name đó theo công tắc mới. Nghĩa máy đổi ⇒ `apply(.changed)` với
    /// nghĩa đang hiện của hàng làm `old` (mockup N6: nghĩa đã sửa tay cũng đổi theo — bấm Cập nhật để sửa lại), cờ "đoán"
    /// theo kết quả. Lượt đã lỗi thời (người dùng bật / tắt tiếp trong lúc chờ) ⇒ bỏ, lượt sau lo.
    @MainActor
    func changeLoose(
        of term: String,
        itemId: UUID,
        to loose: Bool,
        currentNames: @escaping @MainActor () -> [AIExtractedName],
        apply: @escaping @MainActor (LooseOutcome) -> Void
    ) {
        changeOverride(
            of: term, itemId: itemId, label: "\(loose ? "Bật" : "Tắt") Nới đoán tên Latin",
            mutate: { $0.loosensLatin = loose }, isCurrent: { $0.loosensLatin == loose },
            currentNames: currentNames, apply: apply
        )
    }

    /// Hai công tắc **"Tiền tố" / "Hậu tố" của riêng name** ở màn Sửa từ (1.3.1187, anh Bửu: "Cho bật/tắt tiền tố hậu tố
    /// riêng"; trước đó một công tắc chung 1.3.1182): `nil` = không có hai viên (gói cũ chưa có nghĩa máy ghép, name không có
    /// trong đó, họ tộc). Chưa ghi đè ⇒ bật.
    func affixSwitches(of term: String) -> LocalNameFilterDraft.AffixSwitches? {
        guard let entry = autoMeanings?[term], LocalNameFilterMeaningComposer.canRecompose(entry.kind) else { return nil }
        return entry.affixSwitches
    }

    /// Bật / tắt "Tiền tố" hoặc "Hậu tố" (`flavor`) **chỉ cho name `term`** — cùng cách với `changeLoose`: ghi ghi đè ngay
    /// (gói tạm nhớ), xếp lượt ghép lại vào hàng đợi chung, nghĩa máy đổi ⇒ áp lên hàng kể cả nghĩa đã sửa tay. Bật lại ⇒ ghi
    /// `nil` (như lúc lọc) để gói tạm không mang trường thừa; ghi đè chung cũ (`usesAffixes`) chuyển sang hai trường mới.
    @MainActor
    func changeAffixSwitch(
        of term: String,
        itemId: UUID,
        flavor: LocalNameFilterAffixListFlavor,
        to uses: Bool,
        currentNames: @escaping @MainActor () -> [AIExtractedName],
        apply: @escaping @MainActor (LooseOutcome) -> Void
    ) {
        let isPrefix = flavor == .prefix
        changeOverride(
            of: term, itemId: itemId, label: "\(uses ? "Bật" : "Tắt") áp dụng \(flavor.lowercasedNoun)",
            mutate: { entry in
                entry.setAffixes(prefixes: isPrefix ? uses : entry.appliesPrefixes,
                                 suffixes: isPrefix ? entry.appliesSuffixes : uses)
            },
            isCurrent: { (isPrefix ? $0.appliesPrefixes : $0.appliesSuffixes) == uses },
            currentNames: currentNames, apply: apply
        )
    }

    /// Phần chung của hai công tắc riêng của name: `mutate` ghi ghi đè vào nghĩa máy ghép ngay, lượt ghép lại xếp hàng; lượt đã
    /// lỗi thời (`isCurrent` không còn đúng — người dùng bật / tắt tiếp trong lúc chờ) ⇒ bỏ, lượt sau lo.
    @MainActor
    private func changeOverride(
        of term: String,
        itemId: UUID,
        label: String,
        mutate: (inout LocalNameFilterDraft.AutoMeaning) -> Void,
        isCurrent: @escaping (LocalNameFilterDraft.AutoMeaning) -> Bool,
        currentNames: @escaping @MainActor () -> [AIExtractedName],
        apply: @escaping @MainActor (LooseOutcome) -> Void
    ) {
        guard var entry = autoMeanings?[term] else { return }
        mutate(&entry)
        var current = autoMeanings ?? [:]
        current[term] = entry
        autoMeanings = current
        onChange(current)
        let previous = queue
        queue = Task { @MainActor [weak self] in
            await previous?.value
            guard let self, let start = self.autoMeanings?[term], isCurrent(start) else { return }
            guard let built = await self.composeMeanings(
                [Term(term: term, previous: start.meaning, entry: start)],
                reason: label
            )?[term] else {
                apply(.failed)
                return
            }
            // Các `await` ở trên có thể đã để lượt khác ghi `autoMeanings` (hoặc người dùng bật / tắt lại).
            guard var latest = self.autoMeanings?[term], isCurrent(latest) else { return }
            guard built.meaning != latest.meaning else {
                apply(.unchanged)
                return
            }
            latest.meaning = built.meaning
            var updated = self.autoMeanings ?? [:]
            updated[term] = latest
            self.autoMeanings = updated
            self.onChange(updated)
            AppLogger.shared.log("🔎 [LọcName] \(label) cho \(term) ⇒ ghép lại nghĩa")
            guard let item = currentNames().first(where: { $0.id == itemId }), item.suggestedMeaning != built.meaning else {
                apply(.unchanged)
                return
            }
            apply(.changed(Change(old: item.suggestedMeaning, new: built.meaning, isGuessed: built.isGuessed)))
        }
    }

    /// Một name cần ghép nghĩa máy (`composeMeanings`).
    private struct Term {
        let term: String
        let kind: LocalNameFilter.Kind
        let previous: String
        let loosensLatin: Bool?
        let usesPrefixes: Bool
        let usesSuffixes: Bool

        /// Theo mọi ghi đè của `entry`; `kind` khác `nil` ⇒ ghép theo loại đó (đổi Phân loại).
        init(term: String, previous: String, entry: LocalNameFilterDraft.AutoMeaning, kind: LocalNameFilter.Kind? = nil) {
            self.term = term
            self.kind = kind ?? entry.kind
            self.previous = previous
            loosensLatin = entry.loosensLatin
            usesPrefixes = entry.appliesPrefixes
            usesSuffixes = entry.appliesSuffixes
        }
    }

    /// Ghép nghĩa máy cho `terms` bằng đúng bộ ghép của bộ lọc với danh sách hậu tố + tiền tố **hiệu lực của truyện**
    /// (`allSuffixes(bookId:)` / `allPrefixes(bookId:)`, khớp dấu gói tạm) + mô hình Latin khi truyện bật "Ưu tiên tên Latin"
    /// + công tắc "Nới đoán tên Latin" của truyện (term có ghi đè riêng — `loosensLatin` khác `nil` — theo ghi đè) + công
    /// tắc "Áp dụng tiền tố, hậu tố" của từng term; chạy ngoài main. Trả nghĩa theo chữ Hán (thiếu ⇒ không ghép được); `nil`
    /// = bật Latin mà thiếu mô hình (đã log) — nơi gọi không đổi gì. `reason` vào dòng log lỗi.
    @MainActor
    private func composeMeanings(
        _ terms: [Term],
        reason: String
    ) async -> [String: (meaning: String, isGuessed: Bool)]? {
        let bookId = self.bookId
        let suffixes = LocalNameFilterSuffixStore.shared.allSuffixes(bookId: bookId)
        let loosensLatin = LocalNameFilterLatinPreferenceStore.loosensLatin(bookId: bookId)
        var latinModel: LocalNameFilterLatinModel?
        if LocalNameFilterLatinPreferenceStore.shared.prefersLatin(bookId: bookId) {
            do {
                latinModel = try await LocalNameFilterLatinModelGate.shared.model()
            } catch {
                if !(error is CancellationError) {
                    AppLogger.shared.log("❌ [LọcName] Không ghép lại nghĩa sau khi \(reason): thiếu mô hình "
                        + "đoán tên Latin — " + error.localizedDescription)
                }
                return nil
            }
        }
        let model = latinModel
        let prefixes = LocalNameFilterPrefixStore.shared.allPrefixes(bookId: bookId)
        // Bật tên Nhật mà thiếu bảng (tải lỗi) ⇒ như thiếu mô hình Latin: không đổi gì.
        var japaneseNames: LocalNameFilterJapaneseNames?
        if LocalNameFilterLatinPreferenceStore.japanese.isOn(bookId: bookId) {
            japaneseNames = await LocalNameFilterJapaneseNamesGate.shared.tableOrNil(
                context: "Không ghép lại nghĩa sau khi \(reason)"
            )
            if japaneseNames == nil { return nil }
        }
        let japanese = japaneseNames
        // Tên Nhật: học tên rời từ các tên người máy ghép của màn duyệt (như lượt lọc).
        let personTerms = (autoMeanings ?? [:]).compactMap { $0.value.kind == .person ? $0.key : nil }
        return await Task.detached(priority: .userInitiated) { () -> [String: (meaning: String, isGuessed: Bool)] in
            guard let composer = LocalNameFilterMeaningComposer(
                bookId: bookId, suffixes: suffixes, latinModel: model, prefixes: prefixes, loosensLatin: loosensLatin,
                japaneseNames: japanese
            ) else {
                return [:]
            }
            composer.primeJapanese(personTerms: personTerms)
            var result: [String: (meaning: String, isGuessed: Bool)] = [:]
            for item in terms where result[item.term] == nil {
                if let built = composer.meaning(
                    term: item.term, kind: item.kind, previousMeaning: item.previous, loosensLatin: item.loosensLatin,
                    usesPrefixes: item.usesPrefixes, usesSuffixes: item.usesSuffixes
                ) {
                    result[item.term] = built
                }
            }
            return result
        }.value
    }
}
