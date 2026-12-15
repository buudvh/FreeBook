import SwiftUI

/// "Tìm trên tất cả nguồn": nguồn **lỗi** không còn lẫn vào "không có kết quả" (trước đây `LegadoSearchScheduler` nuốt lỗi
/// thành `nil`). Nguồn lỗi giữ lý do + link lỗi (`SourceSearchState.failed`) nhưng **không** chèn khối nào vào giữa danh
/// sách kết quả (danh sách không nhảy khi nguồn lỗi về muộn): cuối danh sách — và dưới câu "Không tìm thấy…" khi không
/// nguồn nào ra kết quả — là một hàng "N nguồn lỗi ›" mở trang `SearchFailedSourcesView` (lý do từng nguồn, "Mở link
/// lỗi", "Thử lại" riêng từng nguồn).
extension SearchView {
    /// Trạng thái phụ của lượt tìm mọi nguồn cho phần nguồn lỗi — gộp một `@State` để `SearchView.swift` không phình.
    struct FailedSourcesState {
        /// Trang danh sách nguồn lỗi đang mở.
        var isShowingPage = false
        /// Từ khoá của lượt tìm mọi nguồn đang hiện — "Thử lại" một nguồn tìm đúng từ này dù ô tìm đã gõ khác.
        var query = ""
        /// Tăng mỗi lượt tìm mới / xoá kết quả: lượt thử lại về muộn của lượt cũ bị bỏ.
        var generation = 0

        mutating func begin(query: String) {
            self.query = query
            generation &+= 1
        }

        mutating func reset() {
            query = ""
            generation &+= 1
            isShowingPage = false
        }
    }

    /// Số nguồn đang lỗi của lượt tìm mọi nguồn (chỉ tính nguồn còn trong phạm vi tìm).
    var failedSourceCount: Int {
        sourceStates.values.reduce(0) { count, state in
            if case .failed = state { return count + 1 }
            return count
        }
    }

    /// Trạng thái hiển thị của một nguồn từ kết quả của `LegadoSearchScheduler` (lượt tìm mọi nguồn lẫn "Thử lại").
    func sourceState(for outcome: LegadoSearchScheduler.Outcome, packageId: String) -> SourceSearchState {
        switch outcome {
        case .found(let results):
            let cleanResults = filterAndDeduplicate(results)
            return cleanResults.isEmpty ? .noResults : .found(results: cleanResults)
        case .skipped:
            return .noResults
        case .failed(let error):
            let sourceUrl = activeExtensions.first { $0.packageId == packageId }?.sourceUrl
            return .failed(
                reason: Self.failureReason(error),
                link: SourceErrorLink.resolve(from: error, fallbacks: [sourceUrl])
            )
        }
    }

    /// Câu lỗi một dòng gọn cho hàng của trang nguồn lỗi.
    private static func failureReason(_ error: Error) -> String {
        let text = error.localizedDescription
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return text.isEmpty ? "Lỗi không rõ" : text
    }

    /// Hàng "N nguồn lỗi ›" — vẽ cuối danh sách kết quả và dưới câu "Không tìm thấy…". Không có nguồn lỗi ⇒ không vẽ gì.
    @ViewBuilder
    var failedSourcesRow: some View {
        let count = failedSourceCount
        if count > 0 {
            Button {
                failedSources.isShowingPage = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("\(count) nguồn lỗi")
                        .foregroundColor(.primary)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.secondary)
                }
                .font(.subheadline)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
            .accessibilityHint("Xem lý do lỗi và thử lại từng nguồn")
        }
    }

    /// Trang danh sách nguồn lỗi (đích của `navigationDestination` ở `SearchView.body`).
    var failedSourcesPage: some View {
        SearchFailedSourcesView(
            sources: activeExtensions.sorted { $0.name < $1.name },
            states: $sourceStates,
            onRetry: { packageId in retryFailedSource(packageId) }
        )
    }

    /// "Thử lại" một nguồn lỗi: tìm lại trang 1 với từ khoá của lượt đang hiện. Kết quả về muộn của lượt cũ (đã tìm lại /
    /// xoá kết quả) hoặc của nguồn đã bị gỡ khỏi phạm vi (tắt NSFW, đổi loại) bị bỏ.
    func retryFailedSource(_ packageId: String) {
        guard let ext = activeExtensions.first(where: { $0.packageId == packageId }) else { return }
        guard case .failed = sourceStates[packageId] else { return }
        // Bản ghi mới nhất (vừa đổi cấu hình / bật DNS mã hoá cho nguồn): `activeExtensions` là bản chụp lúc mở màn.
        let latest = ExtensionLibraryRepository.shared.installedExtension(packageId: packageId) ?? ext
        let target = LegadoSearchScheduler.Target(latest)
        let query = failedSources.query
        let generation = failedSources.generation
        guard !query.isEmpty else { return }
        sourceStates[packageId] = .searching
        Task {
            let outcome = await LegadoSearchScheduler.searchOne(target, query: query)
            await MainActor.run {
                guard self.failedSources.generation == generation, self.sourceStates[packageId] != nil else { return }
                self.sourceStates[packageId] = self.sourceState(for: outcome, packageId: packageId)
                if !self.isSearching { self.searchStatusMessage = self.foundCountMessage }
            }
        }
    }
}
