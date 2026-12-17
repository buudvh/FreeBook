import SwiftUI

/// Header bìa của sheet Mục lục TTS (`TTSQuickChapterListSheet`) — cùng số đo với header sheet mục lục Reader
/// (`ReaderChapterListView.header`): bìa 86×120 bo 6, cách cột chữ 12; tên `.headline` 2 dòng, tác giả `.subheadline`
/// mờ 72%, viên nguồn `.caption2`; cột chữ cao tối thiểu bằng bìa. Chạm bìa ⇒ `onOpenReader` (mở truyện đang đọc).
///
/// Dưới viên nguồn là viên số chương "≡ N chương" cùng kiểu (1.3.1376, anh Bửu: "hiển thị badge số chương ở dưới badge
/// ext", chọn "giống viên tiện ích") — thay hàng "Mục lục (N chương)" đã bỏ của sheet; 0 chương ⇒ không hiện.
///
/// Không còn đồng hồ hẹn giờ trên bìa và nút "Hủy" (2026-12-05, tách sheet Hẹn giờ · mục lục: hẹn giờ ở popup
/// `TTSSleepTimerPopup` và ở ⏱ + "Hủy" của sheet nghe mini). Lề trên do sheet quyết định; lề ngang = lề header chung
/// (`HeaderMetrics.horizontalMargin`).
///
/// Tự giữ reader bìa (`TTSWidgetStateReader`) + tên truyện (`TTSWidgetBarInfoReader`) ⇒ chỉ header vẽ lại theo chúng (reader
/// bìa còn phát mỗi giây lúc hẹn giờ đang đếm), danh sách chương của sheet không bị kéo theo. Tác giả / tên nguồn / tiện
/// ích đọc thẳng `TTSManager.shared` lúc dựng: chỉ đổi khi đổi truyện, mà đổi truyện thì `playingBookId` đã làm header vẽ lại.
struct TTSQuickChapterListHeader: View {
    /// Số chương của mục lục phiên TTS (sheet giữ `TTSChapterListReader`).
    let chapterCount: Int
    let onOpenReader: () -> Void

    @StateObject private var ttsState = TTSWidgetStateReader()
    @StateObject private var info = TTSWidgetBarInfoReader()

    static let coverWidth: CGFloat = 86
    static let coverHeight: CGFloat = 120

    var body: some View {
        let manager = TTSManager.shared
        let packageId = manager.extensionInfo?.packageId ?? ""
        // Viên nguồn như header Reader: tên + icon của tiện ích đã cài; tiện ích đã gỡ ⇒ tên nguồn đã lưu của phiên TTS.
        let ext: Extension? = packageId.isEmpty
            ? nil
            : ExtensionLibraryRepository.shared.installed.first(where: { $0.packageId == packageId })
        let extName = ext?.name ?? ""
        let author = manager.displayedAuthor
        return HStack(alignment: .top, spacing: 12) {
            Button(action: onOpenReader) {
                BookCoverView(
                    bookId: ttsState.snapshot.playingBookId,
                    coverUrl: ttsState.snapshot.playingCoverUrl,
                    width: Self.coverWidth,
                    height: Self.coverHeight,
                    extensionPackageId: packageId
                )
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mở truyện đang đọc")

            VStack(alignment: .leading, spacing: 5) {
                Text(info.bookTitle)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(2)

                if !author.isEmpty {
                    Text(author)
                        .font(.subheadline)
                        .foregroundColor(Color.primary.opacity(0.72))
                        .lineLimit(1)
                }

                sourceBadge(
                    name: extName.isEmpty ? manager.playingBookSourceName : extName,
                    localPath: ext?.localPath ?? "",
                    iconUrl: ext?.iconUrl
                )

                chapterCountBadge
            }
            .frame(maxWidth: .infinity, minHeight: Self.coverHeight, alignment: .topLeading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, HeaderMetrics.horizontalMargin)
        .padding(.bottom, 10)
    }

    /// Viên số chương: cùng khuôn viên nguồn — icon ≡ 12pt + "N chương" `.caption2` nửa đậm, nền xám 12%.
    @ViewBuilder
    private var chapterCountBadge: some View {
        if chapterCount > 0 {
            HStack(spacing: 4) {
                Image(systemName: "list.bullet")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 12, height: 12)
                    .foregroundColor(.secondary)
                Text("\(chapterCount) chương")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.secondary.opacity(0.12), in: Capsule())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(chapterCount) chương")
        }
    }

    /// Viên nguồn như header Reader: icon tiện ích 14pt (thư mục tiện ích rỗng ⇒ icon mảnh ghép) + tên, `.caption2` nửa
    /// đậm trên nền xám 12%.
    @ViewBuilder
    private func sourceBadge(name: String, localPath: String, iconUrl: String?) -> some View {
        if !name.isEmpty {
            HStack(spacing: 4) {
                if localPath.isEmpty {
                    Image(systemName: "puzzlepiece.extension")
                        .resizable()
                        .frame(width: 12, height: 12)
                        .foregroundColor(.secondary)
                } else {
                    ExtensionIconView(localPath: localPath, iconUrl: iconUrl ?? "", size: 14)
                }
                Text(name)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.secondary.opacity(0.12), in: Capsule())
        }
    }
}
