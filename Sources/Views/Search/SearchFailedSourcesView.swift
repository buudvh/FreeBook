import SwiftUI

/// Trang "Nguồn lỗi" của "Tìm trên tất cả nguồn" (mở từ hàng "N nguồn lỗi ›" — `SearchView+FailedSources`): mỗi nguồn lỗi
/// một hàng với lý do, "Thử lại" riêng nguồn đó và "Mở link lỗi" (trình duyệt đóng ⇒ chép cookie rồi tự thử lại nguồn đó).
///
/// `states` là binding tới `sourceStates` của `SearchView` ⇒ hàng đổi tại chỗ khi lượt thử lại về (đang thử / tìm thấy /
/// không có kết quả / lỗi lại). Hàng đã hiện **không** biến mất khi nguồn thử lại thành công — danh sách không nhảy; nguồn
/// lỗi về muộn (lượt tìm còn chạy) nối cuối. Dòng trạng thái giữ chỗ 2 dòng nên hàng không đổi cao giữa các trạng thái.
struct SearchFailedSourcesView: View {
    /// Mọi nguồn có thể có trạng thái (đã xếp theo tên) — trang chỉ vẽ nguồn có trong `states`.
    let sources: [Extension]
    @Binding var states: [String: SearchView.SourceSearchState]
    let onRetry: (String) -> Void

    /// Nguồn đã từng hiện trên trang (giữ hàng khi thử lại thành công).
    @State private var shownIds: [String] = []
    @State private var openingErrorLink: SourceErrorLink?
    /// Nguồn của link đang mở — cookie của nguồn Legado gộp vào kho của nguồn, đóng trình duyệt thì thử lại đúng nguồn này.
    @State private var openingPackageId: String?

    var body: some View {
        let rows = displayedSources
        List { Group {
            Section {
                ForEach(rows, id: \.packageId) { ext in
                    row(ext, state: states[ext.packageId])
                }
            } header: {
                SectionHelpHeader("Nguồn lỗi", paragraphs: [
                    "Các nguồn này lỗi khi tìm (mạng, trang nguồn chặn, tiện ích hỏng…), không phải không có kết quả.",
                    "\"Thử lại\" tìm lại riêng nguồn đó với từ khoá vừa tìm. \"Mở link lỗi\" mở trang gây lỗi trong trình duyệt (qua Cloudflare / đăng nhập), đóng trình duyệt là tự thử lại."
                ])
            }
        }.glassSheetRows() }
        .overlay {
            if rows.isEmpty {
                Text("Không còn nguồn lỗi")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .backPageTitle("Nguồn lỗi")
        .errorLinkBrowser(link: $openingErrorLink, packageId: openingPackageId) {
            if let packageId = openingPackageId { onRetry(packageId) }
        }
        .onAppear { rememberFailedSources() }
        .onChange(of: currentFailedIds) { _, _ in rememberFailedSources() }
    }

    // MARK: - Hàng

    private func row(_ ext: Extension, state: SearchView.SourceSearchState?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(ext.name)
                .font(.headline)
                .lineLimit(1)
            statusLine(state)
                .font(.caption)
                .lineLimit(2, reservesSpace: true)
            HStack(spacing: 10) {
                Button("Thử lại") { onRetry(ext.packageId) }
                    .buttonStyle(.bordered)
                    .disabled(!isFailed(state))
                if case .failed(_, let link) = state {
                    ErrorLinkButton(link: link, presenting: openingBinding(for: ext.packageId), style: .bordered)
                }
            }
            // Nút có kiểu riêng (`.bordered`) ⇒ `List` không kích hoạt mọi nút khi chạm thân hàng.
            .font(.subheadline)
            if case .failed(_, let link) = state {
                // Lỗi tra tên miền ⇒ bật DNS mã hoá riêng cho nguồn rồi thử lại riêng nguồn này (tự ẩn khi không hợp).
                EncryptedDNSRetryButton(link: link, packageId: ext.packageId) { onRetry(ext.packageId) }
                    .font(.subheadline)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func statusLine(_ state: SearchView.SourceSearchState?) -> some View {
        switch state {
        case .failed(let reason, _):
            Text(reason).foregroundColor(.red)
        case .searching:
            HStack(spacing: 6) {
                ProgressView().scaleEffect(0.7)
                Text("Đang thử lại…").foregroundColor(.secondary)
            }
        case .found(let results):
            Text("Đã tìm thấy \(results.count) kết quả — xem ở trang kết quả").foregroundColor(.green)
        case .noResults:
            Text("Không có kết quả").foregroundColor(.secondary)
        case nil:
            Text("Nguồn không còn trong phạm vi tìm").foregroundColor(.secondary)
        }
    }

    private func isFailed(_ state: SearchView.SourceSearchState?) -> Bool {
        if case .failed = state { return true }
        return false
    }

    /// Bấm "Mở link lỗi" của một hàng ⇒ nhớ nguồn của hàng đó cùng lúc với link.
    private func openingBinding(for packageId: String) -> Binding<SourceErrorLink?> {
        Binding(
            get: { openingErrorLink },
            set: { newValue in
                if newValue != nil { openingPackageId = packageId }
                openingErrorLink = newValue
            }
        )
    }

    // MARK: - Danh sách hàng

    private var currentFailedIds: [String] {
        sources.compactMap { ext in
            if case .failed = states[ext.packageId] { return ext.packageId }
            return nil
        }
    }

    /// Nguồn đã hiện giữ chỗ; nguồn lỗi mới (lượt tìm còn chạy) nối cuối.
    private func rememberFailedSources() {
        let known = Set(shownIds)
        let added = currentFailedIds.filter { !known.contains($0) }
        if !added.isEmpty { shownIds.append(contentsOf: added) }
    }

    private var displayedSources: [Extension] {
        let byId = Dictionary(sources.map { ($0.packageId, $0) }, uniquingKeysWith: { first, _ in first })
        let known = Set(shownIds)
        let ids = shownIds + currentFailedIds.filter { !known.contains($0) }
        return ids.compactMap { byId[$0] }
    }
}
