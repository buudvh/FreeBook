import SwiftUI

/// Khối **"Gộp vào Từ Điển Chung"** của `NotificationInboxView`.
///
/// Tách khỏi file chính vì trần **400 dòng vật lý** của repo. Đây là extension **cùng file type** nên vẫn
/// dùng được `@ObservedObject mergeTask` khai ở file chính. `timeLabel(_:)` ở file chính cũng đã bỏ `private` vì lý do
/// tương tự.
///
/// Từ 1.3.1216 Gộp **tự nhập** vào VietPhrase ngay sau khi gộp xong (`DictionaryMergeTask.importMergedResult`) ⇒ mục này chỉ
/// còn hiện lúc đang chạy, hoặc khi lượt nhập lỗi (đã khôi phục bản cũ, file gộp giữ lại để thử lại / xuất / bỏ).
///
/// Bố cục (user chốt 2026-09-30, thay bản cũ nhiều dòng chữ): tiêu đề + **giờ ở góc phải** như các dòng
/// khác, một dòng trạng thái, **3 chip số liệu** `gốc / sửa / xoá`, rồi nút **Nhập vào VietPhrase**
/// full-width nổi bật (việc chính cần người dùng quyết), hàng dưới là **Xuất file** / **Bỏ qua**, và chú
/// thích dài gộp còn **một dòng mờ**.
///
/// Mục này **ghim**: nó không thuộc `NotificationInboxManager` lẫn `NewChapterInboxManager` nên hai hành
/// động của toolbar ("Đánh dấu đã đọc hết" / "Xoá thông báo đã đọc") **không** đụng tới nó. Nó chỉ biến
/// mất khi người dùng chọn **Nhập vào VietPhrase** hoặc **Bỏ qua**.
extension NotificationInboxView {

    @ViewBuilder
    func mergeTaskRow() -> some View {
        HStack(alignment: .top, spacing: 12) {
            mergeTaskIcon
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Gộp từ điển VietPhrase")
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(timeLabel(mergeTask.displayDate))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(mergeTask.statusText)
                    .font(.footnote)
                    .foregroundStyle(mergeTask.isFailed ? Color.red : Color.secondary)

                if let progress = mergeTask.runningProgress {
                    ProgressView(value: progress)
                    Text(mergeTask.runningNote ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if mergeTask.hasResult {
                    mergeTaskCounts
                    mergeTaskActions
                } else if mergeTask.isFailed {
                    mergeTaskFailureActions
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// Icon nhấp nháy khi đang gộp. Dùng `symbolEffect(.pulse, options: .repeating)` (iOS 17) thay vì tự
    /// chạy timer + `opacity`: hiệu ứng do hệ thống lo nên không tốn vòng lặp vẽ nào.
    @ViewBuilder
    private var mergeTaskIcon: some View {
        if mergeTask.isRunning {
            Image(systemName: "arrow.triangle.merge")
                .foregroundStyle(Color.teal)
                .font(.title3)
                .symbolEffect(.pulse, options: .repeating)
        } else if mergeTask.hasResult {
            Image(systemName: "tray.and.arrow.down.fill")
                .foregroundStyle(Color.teal)
                .font(.title3)
        } else {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
                .font(.title3)
        }
    }

    /// Chip `gốc / sửa / xoá`. Khi không có số liệu chi tiết (file còn từ phiên trước mà `UserDefaults`
    /// chưa kịp ghi) thì lùi về **một** dòng tổng số từ, không hiện chip rỗng.
    @ViewBuilder
    private var mergeTaskCounts: some View {
        if let counts = mergeTask.summaryCounts {
            HStack(spacing: 8) {
                mergeCountChip("gốc", counts.base)
                mergeCountChip("sửa", counts.custom)
                mergeCountChip("xoá", counts.deleted)
            }
        } else if mergeTask.isMetaMissing {
            // File `VietPhraseMerged.txt` sinh từ bản app cũ nên chưa có meta kèm theo. **Không** đọc lại
            // file để đếm (chính là thứ từng làm đơ app) — nói rõ cho người dùng biết đường gộp lại.
            Text("Số liệu chưa có — gộp lại để cập nhật.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Text("\(mergeTask.resultRecordCount) từ")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func mergeCountChip(_ label: String, _ value: Int) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(value)")
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .overlay(
            Capsule().stroke(Color.secondary.opacity(0.35), lineWidth: 0.5)
        )
    }

    @ViewBuilder
    private var mergeTaskActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                applyMergeResult()
            } label: {
                Group {
                    if mergeTask.isImporting {
                        ProgressView()
                    } else {
                        Text("Nhập vào VietPhrase")
                    }
                }
                .frame(maxWidth: .infinity)
                .foregroundColor(.white)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0.204, green: 0.780, blue: 0.349))
            .disabled(mergeTask.isImporting)

            HStack(spacing: 8) {
                ShareLink(item: mergeTask.mergedFileURL) {
                    Text("Xuất file").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(role: .destructive) {
                    mergeTask.discardResult()
                } label: {
                    Text("Bỏ qua").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(mergeTask.isImporting)
            }

            Text("VietPhraseMerged.txt · có sao lưu, lỗi thì tự khôi phục")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var mergeTaskFailureActions: some View {
        HStack(spacing: 8) {
            Button("Thử lại") { mergeTask.startMerge() }
                .buttonStyle(.bordered)
            Button("Bỏ qua", role: .destructive) { mergeTask.discardResult() }
                .buttonStyle(.bordered)
        }
        .font(.footnote)
    }

    /// Nhập lại file gộp vào từ điển gốc (thử lại sau lượt tự nhập lỗi). Lỗi hiện ở dòng trạng thái đỏ của mục này
    /// (`statusText` của `.failed` — không dùng toast: `ToastManager` ghi vào chính hộp thư đang mở).
    func applyMergeResult() {
        guard !mergeTask.isImporting else { return }
        Task { await mergeTask.importMergedResult(announcesFailure: false) }
    }
}
