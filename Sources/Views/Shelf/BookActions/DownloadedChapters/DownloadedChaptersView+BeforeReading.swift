import SwiftUI

/// Dòng "Đang đọc: <tên chương> · Chọn N chương trước" của màn "Chương đã tải" (1.3.1367, anh Bửu: "thêm option xóa các
/// chương trước chương đang đọc nữa nhé, thêm cho cả truyện chữ và truyện tranh nữa"). Bấm ⇒ chế độ chọn, các chương đã tải
/// có chỉ số **logic** nhỏ hơn chương đang đọc được tích sẵn (mục lục đảo ngược cũng vậy); chương đang đọc và sau nó không
/// đụng tới. Xoá vẫn qua nút đỏ ở đáy (hỏi lại, chặn khi đang tải / xuất) — bỏ tích được trước khi xoá.
///
/// Dòng luôn có mặt, cao cố định (luật thiết kế): chưa đếm xong ⇒ "Đang đọc: …"; không có chương nào trước ⇒ chỉ ghi
/// "Không có chương đã tải nào trước chương đang đọc". Phim không có dòng này.
extension DownloadedChaptersView {

    /// Mốc: chương đang mở của Reader, không thì tiến độ đã lưu.
    var readingIndex: Int { currentChapterIndex ?? book.currentChapterIndex }

    /// Chương đã tải (xoá được) đứng trước chương đang đọc.
    var beforeReadingIndices: [Int] {
        items.compactMap { $0.isDeletable && $0.index < readingIndex ? $0.index : nil }
    }

    @ViewBuilder
    var readingRow: some View {
        if !isVideo {
            let count = beforeReadingIndices.count
            HStack(spacing: 8) {
                Text(readingLabel(count: count))
                    .font(.subheadline)
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                if count > 0 {
                    Button("Chọn \(count) chương trước", action: selectBeforeReading)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .buttonStyle(.borderless)
                        .disabled(isDeleting)
                }
            }
            .frame(height: 32)
            .padding(.horizontal, HeaderMetrics.horizontalMargin)
            .padding(.bottom, 6)
        }
    }

    private func readingLabel(count: Int) -> String {
        guard let listing else { return "Đang đọc: …" }
        if count == 0 { return "Không có chương đã tải nào trước chương đang đọc" }
        return "Đang đọc: \(listing.currentChapterTitle ?? "Chương \(readingIndex + 1)")"
    }

    /// Thay vùng chọn bằng các chương trước chương đang đọc; xoá chữ tìm để thấy đủ hàng đã chọn.
    func selectBeforeReading() {
        let indices = beforeReadingIndices
        guard !indices.isEmpty, !isDeleting else { return }
        searchText = ""
        isSelecting = true
        selected = Set(indices)
        anchorIndex = indices.last
    }
}
