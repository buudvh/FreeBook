import SwiftUI

/// Mục **Phạm vi lọc** của sheet "Lọc name local" (tách khỏi `+Setup` ở 1.3.1166): chọn chương bắt đầu theo 4 kiểu như
/// "Lọc name nhiều chương" của AI (`ReaderAIBatchPromptSheet`) — chương đang đọc, **tiếp nối lần lọc trước** (2026-11-29,
/// anh Bửu: "làm thêm option chương trước kia lọc như AI"; điểm tiếp nối **riêng** của Lọc name local,
/// `LocalNameFilterResumeStore`, không đọc / ghi `AINameScanScopeStore`), chương đầu tiên, "Chọn chương…"
/// (`ReaderAINameScanChapterPickerView`) — + "Số lượng chương" (`ChapterLimitPicker`, mặc định Tất cả). Mặc định: còn chương
/// sau điểm tiếp nối ⇒ Tiếp nối; không thì chương đang đọc; không còn chương đã tải nào từ đó ⇒ chương đầu tiên. Lưu xong ở
/// màn duyệt ⇒ về đây, chọn lại theo mặc định (`LocalNameFilterSheet.save`). Ô chương chỉ ghi tên chương (không "ch.N");
/// tên rỗng mới ghi "Chương N". Mọi con số tính trên RAM từ danh sách chương nạp một lần.
extension LocalNameFilterSheet {
    // MARK: - Tính phạm vi (trên RAM)

    /// Giới hạn thật: mốc "Tuỳ chọn" quy đổi thành số chương đang kéo.
    var limitValue: Int? {
        let effective = limitOption == ChapterLimitOption.custom
            ? ChapterLimitOption(rawValue: ChapterLimitOption.clampCustom(customLimit))
            : limitOption
        return effective.limitValue
    }

    /// Vị trí (trong `chapters`) của chương đã tải đầu tiên có chỉ số ≥ `index`.
    private func firstPosition(atOrAfter index: Int) -> Int? {
        chapters?.firstIndex { $0.index >= index }
    }

    /// Vị trí chương bắt đầu của từng kiểu; `nil` = kiểu đó không còn chương nào.
    private func startPosition(for start: ScanStart) -> Int? {
        switch start {
        case .current:
            return firstPosition(atOrAfter: chapterIndex)
        case .resume:
            guard let resume = resumeChapterIndex else { return nil }
            return firstPosition(atOrAfter: resume + 1)
        case .first:
            return (chapters?.isEmpty ?? true) ? nil : 0
        case .custom:
            guard let custom = customChapterIndex else { return nil }
            return chapters?.firstIndex { $0.index == custom }
        }
    }

    /// Mặc định như sheet AI: còn chương sau điểm tiếp nối ⇒ "Tiếp nối"; không thì chương đang đọc; không còn chương nào từ
    /// đó trở đi ⇒ chương đầu tiên.
    private var defaultStart: ScanStart {
        if startPosition(for: .resume) != nil { return .resume }
        return startPosition(for: .current) != nil ? .current : .first
    }

    private var activeStart: ScanStart { pickedStart ?? defaultStart }

    /// Số chương sẽ lọc: từ chương bắt đầu tới hết, kẹp theo "Số lượng chương". `nil` = đang nạp.
    var effectiveCount: Int? {
        guard let chapters else { return nil }
        guard let start = startPosition(for: activeStart) else { return 0 }
        let available = chapters.count - start
        guard let limit = limitValue else { return available }
        return min(limit, available)
    }

    var canStart: Bool {
        (effectiveCount ?? 0) > 0
    }

    /// Chỉ số chương bắt đầu đưa cho `fetchDownloadedChapters`; "Chương đầu tiên" ⇒ `nil` (từ chương đã tải đầu tiên).
    var fromChapterIndexForRun: Int? {
        guard activeStart != .first, let chapters, let start = startPosition(for: activeStart) else { return nil }
        return chapters[start].index
    }

    var scopeSummaryText: String {
        guard let chapters, let count = effectiveCount else { return "Đang tính…" }
        guard count > 0 else {
            return chapters.isEmpty ? "Chưa có chương nào đã tải" : "Không có chương nào để lọc"
        }
        return "Sẽ lọc \(count) chương đã tải"
    }

    /// Tên chương ở ô chọn: chỉ tên, rỗng mới "Chương N" (không tiền tố số thứ tự).
    private func chapterName(_ chapter: AINameScanChapter) -> String {
        chapter.title.isEmpty ? "Chương \(chapter.number)" : chapter.title
    }

    // MARK: - Hàng chọn

    /// Các dòng chọn chương bắt đầu — không ghi gì xuống bộ nhớ. "Tiếp nối lần lọc trước" chỉ hiện khi truyện đã có điểm
    /// tiếp nối; đã lọc hết chương đã tải ⇒ mờ, không chọn được.
    @ViewBuilder
    func scopeRows(_ chapters: [AINameScanChapter]) -> some View {
        radioRow(
            title: "Chương đang đọc",
            subtitle: startPosition(for: .current).map { chapterName(chapters[$0]) }
                ?? "Không có chương đã tải từ chương đang đọc trở đi",
            isSelected: activeStart == .current
        ) {
            pickedStart = .current
        }

        if resumeChapterIndex != nil {
            let resumePosition = startPosition(for: .resume)
            radioRow(
                title: "Tiếp nối lần lọc trước",
                subtitle: resumePosition.map { chapterName(chapters[$0]) } ?? "Đã lọc hết chương đã tải",
                isSelected: activeStart == .resume
            ) {
                pickedStart = .resume
            }
            .disabled(resumePosition == nil)
            .opacity(resumePosition == nil ? 0.45 : 1)
        }

        radioRow(
            title: "Chương đầu tiên",
            subtitle: chapters.first.map { chapterName($0) } ?? "Chưa có chương nào đã tải",
            isSelected: activeStart == .first
        ) {
            pickedStart = .first
        }

        NavigationLink {
            ReaderAINameScanChapterPickerView(
                chapters: chapters,
                selectedIndex: customChapterIndex ?? startPosition(for: activeStart).map { chapters[$0].index }
            ) { index in
                customChapterIndex = index
                pickedStart = .custom
            }
        } label: {
            radioLabel(
                title: "Chọn chương…",
                subtitle: startPosition(for: .custom).map { chapterName(chapters[$0]) },
                isSelected: activeStart == .custom
            )
        }
        .disabled(chapters.isEmpty)
        .opacity(chapters.isEmpty ? 0.45 : 1)
    }

    private func radioRow(
        title: String,
        subtitle: String?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            radioLabel(title: title, subtitle: subtitle, isSelected: isSelected)
        }
        .buttonStyle(.plain)
    }

    private func radioLabel(title: String, subtitle: String?, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .foregroundColor(isSelected ? .accentColor : .secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundColor(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer()
        }
        .contentShape(Rectangle())
    }
}
