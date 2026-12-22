import SwiftUI

/// Bước chọn của sheet "Lọc name local" (mockup khung 2; bản LAC khung 1 / 5; nghĩa tên tây huyễn khung 1; phân loại name
/// khung 5): hàng Lịch sử lọc (`+History`), Phạm vi lọc, Loại cần tìm (`+Categories`), Tuỳ chọn ("Ít nhất N
/// lần", "Độ dài name", "Ưu tiên tên Latin" / "Ưu tiên tên Nhật" theo truyện), Danh sách (Hậu tố, Tiền tố, Họ, Không phải name).
///
/// Phạm vi lọc (chọn chương bắt đầu, tiếp nối lần lọc trước, số lượng chương) ở `+Scope`.
extension LocalNameFilterSheet {
    // MARK: - Form

    var setupForm: some View {
        Form { Group {
            if let notice = session.notice {
                Section {
                    noticeRow(notice)
                }
            }

            historySection

            Section {
                if let chapters {
                    scopeRows(chapters)
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Đang nạp danh sách chương…")
                            .foregroundColor(.secondary)
                    }
                }

                ChapterLimitPicker.optionPicker(option: $limitOption)

                if limitOption == ChapterLimitOption.custom {
                    ChapterLimitPicker.customRow(customLimit: $customLimit)
                }
            } header: {
                SectionHelpHeader("Phạm vi lọc", paragraphs: ["Chỉ lọc các chương đã tải, bắt đầu từ chương chọn ở dưới. \"Số lượng chương\" giới hạn số chương đọc, tính từ chương bắt đầu."])
            } footer: {
                Text(scopeSummaryText)
                    .foregroundColor(effectiveCount == 0 ? .red : .secondary)
            }

            categoriesSection

            Section {
                HStack(spacing: 12) {
                    Text("Ít nhất")
                    Spacer(minLength: 8)
                    Picker("Ít nhất", selection: $minCount) {
                        ForEach(Self.minCountChoices, id: \.self) { value in
                            Text("\(value)").tag(value)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 190)
                    Text("lần")
                        .foregroundColor(.secondary)
                }

                lengthRow

                HelpLabeledToggle(
                    title: "Ưu tiên tên Latin",
                    help: [
                        "Bật cho truyện **tây huyễn**: tên phiên âm lấy nghĩa chữ Latin trong từ điển (班森 Ban Sâm/Benson ⇒ Benson); tên chưa có trong từ điển thì máy đoán (伽罗斯 ⇒ Garos) và gắn nhãn **đoán** ở màn duyệt để kiểm lại.",
                        "Nhớ riêng cho từng truyện. Đừng bật cho truyện Trung: 史莱克 sẽ thành Shrek.",
                        "Lần đầu bật cần tải mô hình đoán tên (~150 KB); tải lỗi thì vẫn lọc, chỉ không chọn nghĩa Latin."
                    ],
                    isOn: Binding(
                        get: { prefersLatinNames },
                        set: { value in
                            prefersLatinNames = value
                            LocalNameFilterLatinPreferenceStore.shared.setPrefersLatin(value, bookId: bookId)
                        }
                    )
                )

                looseLatinRow

                HelpLabeledToggle(
                    title: "Ưu tiên tên Nhật",
                    help: [
                        "Bật cho truyện bối cảnh **Nhật**: tên người chưa có trong từ điển ghép thành romaji theo bảng họ / tên Nhật đóng sẵn trong app (漩涡鸣人 ⇒ Uzumaki Naruto, 山中莉野 ⇒ Yamanaka Rino). Nửa nào lấy từ từ điển tên Nhật ngoài hoặc đoán theo từng chữ thì gắn nhãn **đoán** ở màn duyệt để kiểm lại.",
                        "Chỉ áp cho tên người. Nhớ riêng cho từng truyện. Đừng bật cho truyện Trung: tên Trung có thể bị đọc thành romaji."
                    ],
                    isOn: Binding(
                        get: { prefersJapaneseNames },
                        set: { value in
                            prefersJapaneseNames = value
                            LocalNameFilterLatinPreferenceStore.japanese.setOn(value, bookId: bookId)
                        }
                    )
                )

                HelpLabeledToggle(
                    title: "Thêm địa danh / tổ chức bằng model nhận tên",
                    help: [
                        "Chạy thêm một model nhận tên nhỏ (~33 MB, tự train, chạy trên máy) cạnh bộ lọc hiện có, chỉ để **thêm** địa danh / tổ chức mà bộ lọc bỏ sót (蜃龙秘境, 雪鹰部落). Không bỏ name nào, không thêm tên người. Đo trên 11 truyện: thêm khoảng 120 địa danh / tổ chức đúng, lẫn vài cụm rác.",
                        "Chung cho mọi truyện. Lần đầu bật cần tải model; lọc chậm hơn (chưa đo trên máy) — thấy nóng máy thì tắt. Tải hoặc nạp lỗi thì vẫn lọc như bình thường."
                    ],
                    isOn: Binding(
                        get: { usesNERModel },
                        set: { value in
                            usesNERModel = value
                            LocalNameFilterNERSwitch.isOn = value
                        }
                    )
                )
            } header: {
                SectionHelpHeader("Tuỳ chọn", paragraphs: [
                    "**Ít nhất N lần**: chỉ giữ name xuất hiện từ chừng ấy lần trở lên trong các chương đã chọn. Lọc ít chương thì nên hạ xuống 2.",
                    "**Độ dài name**: chỉ giữ name dài trong khoảng đã kéo, đếm theo chữ Hán (không tính dấu ·), áp cho mọi name kể cả name đã có. Đầu phải ở 10+ là không giới hạn; mặc định 2 – 10+ giữ mọi name như trước. Lựa chọn được nhớ cho lần lọc sau."
                ])
            }

            Section {
                listRow("Hậu tố", count: suffixCount, bookCount: suffixBookCount) {
                    LocalNameFilterSuffixListView(flavor: .suffix, bookId: bookId)
                }
                listRow("Tiền tố", count: prefixCount, bookCount: prefixBookCount) {
                    LocalNameFilterSuffixListView(flavor: .prefix, bookId: bookId)
                }
                listRow("Họ", count: surnameCount) {
                    LocalNameFilterSurnameListView()
                }
                listRow("Không phải name", count: blockedCount, bookCount: blockedBookCount) {
                    LocalNameFilterBlocklistView(bookId: bookId)
                }
                NavigationLink {
                    LocalNameFilterCharSetGroupsView()
                } label: {
                    LabeledContent("Bộ chữ của luật", value: charSetSummary)
                }
            } header: {
                SectionHelpHeader("Danh sách", paragraphs: [
                    "Dùng chung cho mọi truyện. Số bên phải là số mục trong từng danh sách; Hậu tố / Tiền tố / Không phải name còn có danh sách **riêng của truyện này** (\"· N riêng\", chip Riêng truyện trong màn danh sách) — hậu tố / tiền tố cùng chữ thì bản riêng thắng, Không phải name chặn theo cả hai.",
                    "**Hậu tố**: ghép nghĩa name theo loại — địa danh, tổ chức, thuật ngữ (落霞镇 ⇒ Lạc Hà trấn) và danh xưng sau tên người, loại Nhân danh (陈长老 ⇒ Trần trưởng lão). **Tiền tố**: 老 / 小… đứng trước tên Latin (老尼尔 ⇒ lão Neil). Hai danh sách này chỉ dùng để dịch nghĩa; việc dò name dùng bộ hậu tố cố định trong app.",
                    "**Họ**: họ bộ lọc dùng để nhận ra tên người và đọc âm họ, riêng với Danh sách họ của rule dịch nhanh.",
                    "**Không phải name**: cụm đã loại, lần lọc sau không hiện nữa — ở riêng truyện này hoặc ở mọi truyện.",
                    "**Bộ chữ của luật**: các bộ chữ luật lọc dùng để dò, phân loại và bỏ rác (đuôi dò, giới từ đứng trước hậu tố, hư từ…) — sửa, nhập, xuất, khôi phục bản gốc được; chung mọi truyện."
                ])
            }
        }.glassSheetRows() }
        // `onAppear` của gốc chạy lại mỗi lần quay về từ màn quản lý / màn duyệt / màn đang lọc ⇒ số, công tắc Latin / tên
        // Nhật và điểm tiếp nối luôn mới.
        .onAppear { refreshListCounts() }
        .task { await loadChapters() }
        .task { await loadHistory() }
    }

    /// Hàng **"Nới đoán tên Latin"** (2026-11-28, mockup https://claude.ai/artifact/JwiiU3XFYTk7Rz1hAMS7G2 khung N5) ngay dưới
    /// "Ưu tiên tên Latin": tên + `?` + dòng phụ, công tắc chỉ bật được khi "Ưu tiên tên Latin" bật (tắt ⇒ mờ, hiện tắt; giá
    /// trị đã lưu giữ nguyên để bật lại Latin là có lại). Nhớ theo truyện (`LocalNameFilterLatinPreferenceStore.loose`).
    private var looseLatinRow: some View {
        HStack(spacing: 2) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 2) {
                    Text("Nới đoán tên Latin")
                    SectionHelpButton(accessibilityLabel: "Giải thích Nới đoán tên Latin", paragraphs: [
                        "Tên kiểu Latin có tiền tố / hậu tố (古赫密斯语, 霍伊河): phần lõi còn lại không có trong từ điển thì máy chỉ đoán khi **mọi** chữ của lõi là chữ phiên âm. Bật ⇒ chỉ cần **một nửa** số chữ.",
                        "Đo thử: bật làm 3 name đổi nghĩa, cả 3 xấu đi (小罗子 ⇒ tiểu Roko, 姜博海 ⇒ Djanbo hải) — nên để tắt, chỉ bật khi truyện có nhiều tên Latin lạ. Muốn nới cho riêng một name thì bật ở màn Sửa từ của name đó.",
                        "Chỉ bật được khi **Ưu tiên tên Latin** đang bật. Nhớ riêng cho từng truyện."
                    ])
                }
                Text("Lõi chỉ cần ½ số chữ là chữ phiên âm")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer(minLength: 8)
            Toggle("Nới đoán tên Latin", isOn: Binding(
                get: { prefersLatinNames && loosensLatinGuess },
                set: { value in
                    loosensLatinGuess = value
                    LocalNameFilterLatinPreferenceStore.loose.setOn(value, bookId: bookId)
                }
            ))
            .labelsHidden()
            .disabled(!prefersLatinNames)
        }
        .opacity(prefersLatinNames ? 1 : 0.45)
    }

    /// Hàng "Độ dài name" (L15, mockup khung 5): tiêu đề + khoảng đang chọn bên phải ("2 – 10+ chữ"), thanh kéo hai đầu.
    private var lengthRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text("Độ dài name")
                Spacer(minLength: 8)
                Text(verbatim: LocalNameFilterLengthRangeSlider.rangeText(lower: minLengthSetting, upper: maxLengthSetting))
                    .monospacedDigit()
                    .foregroundColor(.secondary)
            }
            LocalNameFilterLengthRangeSlider(lower: $minLengthSetting, upper: $maxLengthSetting)
        }
        .padding(.vertical, 4)
    }

    /// Một hàng của mục "Danh sách": tên + số mục (kiểu Việt, "1.299"; có mục riêng của truyện ⇒ "1.299 · 3 riêng") + mũi
    /// tên, đẩy màn quản lý vào `NavigationStack` của sheet.
    private func listRow<Destination: View>(
        _ title: String,
        count: Int,
        bookCount: Int = 0,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        let total = LocalNameFilterAffixKindFilterBar.formattedCount(count)
        let value = bookCount > 0 ? "\(total) · \(LocalNameFilterAffixKindFilterBar.formattedCount(bookCount)) riêng" : total
        return NavigationLink {
            destination()
        } label: {
            LabeledContent(title, value: value)
        }
    }

    private func noticeRow(_ notice: LocalNameFilterSession.Notice) -> some View {
        let isError: Bool
        let message: String
        switch notice {
        case .info(let text):
            isError = false
            message = text
        case .error(let text):
            isError = true
            message = text
        }
        return Label {
            Text(message)
                .foregroundColor(isError ? .red : .primary)
        } icon: {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "info.circle")
                .foregroundColor(isError ? .red : .secondary)
        }
    }

    // MARK: - Nạp dữ liệu

    private func refreshListCounts() {
        suffixCount = LocalNameFilterSuffixStore.shared.count
        prefixCount = LocalNameFilterPrefixStore.shared.count
        suffixBookCount = LocalNameFilterSuffixStore.shared.bookStore.count(bookId: bookId)
        prefixBookCount = LocalNameFilterPrefixStore.shared.bookStore.count(bookId: bookId)
        surnameCount = QuickTranslationSurnameStore.nameFilter.summary().total
        blockedCount = LocalNameFilterBlocklistStore.shared.count
        blockedBookCount = LocalNameFilterBookBlocklistStore.shared.count(bookId: bookId)
        prefersLatinNames = LocalNameFilterLatinPreferenceStore.shared.prefersLatin(bookId: bookId)
        loosensLatinGuess = LocalNameFilterLatinPreferenceStore.loose.isOn(bookId: bookId)
        prefersJapaneseNames = LocalNameFilterLatinPreferenceStore.japanese.isOn(bookId: bookId)
        usesNERModel = LocalNameFilterNERSwitch.isOn
        resumeChapterIndex = LocalNameFilterResumeStore.shared.chapterIndex(bookId: bookId)
        charSetModifiedCount = LocalNameFilterCharSetStore.shared.modifiedCount()
    }

    /// "35 bộ" / "35 bộ · 2 đã sửa" ở hàng Bộ chữ của luật.
    private var charSetSummary: String {
        let total = "\(LocalNameFilterCharSetID.allCases.count) bộ"
        return charSetModifiedCount > 0 ? "\(total) · \(charSetModifiedCount) đã sửa" : total
    }

    /// Nạp danh sách chương đã tải **một lần**; `.task` của gốc chạy lại khi quay về từ trang con ⇒ đã nạp thì thôi.
    private func loadChapters() async {
        guard chapters == nil else { return }
        let loaded = await AIBookDataInspector.shared.nameScanChapters(
            bookId: bookId,
            translatesTitles: translatesChapterTitles,
            convertsTraditionalToSimplified: convertsTraditionalToSimplified
        )
        // Bị huỷ giữa chừng (đẩy màn quản lý danh sách trước khi nạp xong) ⇒ tên chương chưa dịch hết; để `.task` nạp
        // lại khi quay về thay vì giữ bản dở.
        guard !Task.isCancelled else { return }
        await MainActor.run {
            self.chapters = loaded
        }
    }
}
