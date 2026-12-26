import SwiftUI

/// Màn "Thống kê" (Cài đặt › Thư Viện): giờ đọc và giờ nghe theo tuần / tháng / năm / tất cả. Chỉ đọc
/// `ReadingStatsStore`; đếm giờ là việc của `ReadingStatsTracker`.
struct ReadingStatsView: View {
    private static let maximumBooks = 10

    @AppStorage(RepositoryFilterPolicy.includeNsfwDefaultsKey) private var includeNsfw = false
    @State private var period: ReadingStatsSummary.Period = .week
    @State private var months: [String: ReadingStatsMonth]?

    var body: some View {
        let summary = months.map { ReadingStatsSummary.make(period: period, months: $0) }
        Form { Group {
            Section {
                Picker("Kỳ", selection: $period) {
                    ForEach(ReadingStatsSummary.Period.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            if let summary {
                totals(summary)
                chart(summary)
                topBooks(summary)
            }
        }.glassSheetRows() }
        .backPageTitle("Thống kê")
        .task {
            ReadingStatsTracker.shared.flush()
            months = await Task.detached(priority: .userInitiated) { ReadingStatsStore.loadAll() }.value
        }
    }

    // MARK: - Các phần

    private func totals(_ summary: ReadingStatsSummary) -> some View {
        Section {
            HStack(spacing: 0) {
                tile(Self.duration(summary.total), caption: period.phrase)
                Divider()
                tile("\(summary.streakDays) ngày", caption: "liên tục").padding(.leading, 16)
            }
        }
    }

    private func chart(_ summary: ReadingStatsSummary) -> some View {
        Section {
            if summary.total > 0 {
                ReadingStatsChart(summary: summary, period: period)
            } else {
                Text("Chưa có số liệu \(period.phrase).")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        } header: {
            SectionHelpHeader("Đọc và nghe", paragraphs: [
                "Đọc: thời gian mở truyện chữ, truyện tranh. Để yên màn đọc 2 phút thì ngừng đếm.",
                "Nghe: thời gian TTS hoặc âm thanh đang phát, kể cả khi tắt màn hình. Vừa đọc vừa nghe thì tính là nghe. Phim không được đếm.",
                "Truyện của tiện ích không lưu lịch sử chỉ được cộng vào tổng giờ, không ghi tên truyện."
            ])
        }
    }

    @ViewBuilder
    private func topBooks(_ summary: ReadingStatsSummary) -> some View {
        let books = Array(RepositoryFilterPolicy.excludingNsfwBooks(
            summary.books, includeNsfw: includeNsfw, bookId: { $0.bookId }, packageId: { $0.info.packageId }
        ).prefix(Self.maximumBooks))
        if let longest = books.first?.seconds, longest > 0 {
            Section(header: Text("Nhiều nhất \(period.phrase)")) {
                ForEach(books) { row($0, longest: longest) }
            }
        }
    }

    private func tile(_ value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(caption)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func row(_ book: ReadingStatsSummary.BookTotal, longest: Int) -> some View {
        let options = BookDisplayTranslation.listOptions(bookId: book.bookId, packageId: book.info.packageId)
        return HStack(spacing: 12) {
            // Truyện có thể đã xoá khỏi thư viện: không ghi bìa xuống đĩa để khỏi thành file mồ côi.
            BookCoverView(
                bookId: book.bookId, coverUrl: book.info.coverUrl, width: 34, height: 46,
                extensionPackageId: book.info.packageId, persistsCover: false
            )
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(BookDisplayTranslation.title(book.info.title, options))
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(Self.duration(book.seconds))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: Double(book.seconds), total: Double(longest))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// "47 phút", "5 giờ", "11 giờ 47".
    static func duration(_ seconds: Int) -> String {
        let minutes = seconds / 60
        guard minutes >= 60 else { return "\(minutes) phút" }
        return minutes % 60 == 0 ? "\(minutes / 60) giờ" : "\(minutes / 60) giờ \(minutes % 60)"
    }
}
