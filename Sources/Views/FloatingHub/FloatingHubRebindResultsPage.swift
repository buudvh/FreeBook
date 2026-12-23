import SwiftUI

/// Trang con "Kết quả chuyển nguồn" của sheet hub (`FloatingHubSheet.Page.rebindResults`, 1.3.1413 — anh Bửu chọn "Sửa lỗi +
/// danh sách kết quả ở hub"): mỗi truyện của các lượt chuyển truyện mất nguồn một dòng, truyện chưa chuyển được
/// đứng trước kèm lý do. Mở từ ô kết quả ở mục "Cần xem" hoặc chạm toast của lượt. Chỉ để đọc, dòng không bấm được.
///
/// Trang **nhỏ** như "Tác vụ AI"; dài quá màn thì sheet đo trước tự cuộn (`scrollsWhenTall`). Hiện ⇒ `markResultsSeen` (nút
/// hub thôi nháy vì lỗi).
struct FloatingHubRebindResultsPage: View {
    let results: [MissingSourceRebindResult]
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            header
            ForEach(results.filter { !$0.isSwitched }) { row($0) }
            ForEach(results.filter(\.isSwitched)) { row($0) }
        }
        .onAppear { MissingSourceRebindCoordinator.shared.markResultsSeen() }
        .onChange(of: results) { MissingSourceRebindCoordinator.shared.markResultsSeen() }
    }

    /// Như trang "Kiểm tra nguồn" (`FloatingHubSourceCheckListView.header`).
    private var header: some View {
        HStack(spacing: 0) {
            HeaderBackButton(action: onBack)

            Text("Kết quả chuyển nguồn")
                .font(.system(size: HeaderMetrics.rowTitleFontSize, weight: .bold))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .truncationMode(.tail)
                .padding(.leading, -HeaderBackButton.titleOverlap)
                .allowsHitTesting(false)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)
        }
    }

    private func row(_ result: MissingSourceRebindResult) -> some View {
        HStack(spacing: 12) {
            Image(systemName: result.isSwitched ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(result.isSwitched ? Color.green : Color.red)
                .frame(width: 28, height: 28)
                .accessibilityLabel(Text(result.isSwitched ? "Đã chuyển" : "Chưa chuyển được"))

            VStack(alignment: .leading, spacing: 2) {
                Text(MissingSourceRebindRunner.displayTitle(result))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(result.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .hubSheetPanelRow()
        .accessibilityElement(children: .combine)
    }
}
