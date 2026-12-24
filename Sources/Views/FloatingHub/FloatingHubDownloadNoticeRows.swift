import SwiftUI

/// Các ô **file trình duyệt tải xong** ở mục "Cần xem" của sheet hub (1.3.1421, anh Bửu duyệt mockup
/// https://claude.ai/artifact/PF57YR34Ekf7oHPXApoier): file tải xong lúc trình duyệt đã đóng mà cần anh quyết định.
///
/// - Tiện ích / giọng vtts / bản sao lưu: tiêu đề là câu hỏi, dòng phụ nói rõ có thay bản đang có không; nút Cài / Nhập /
///   Thêm làm ngay (`BrowserDownloadProcessor.performHeldFile`), đang làm ⇒ vòng xoay.
/// - Loại khác: nút Lưu ⇒ đóng sheet hub rồi mở bảng chia sẻ (`onShare`).
/// - × ⇒ bỏ file (xoá khỏi thư mục tạm).
///
/// Cùng khung ô với `FloatingHubNoticeSection`.
struct FloatingHubDownloadNoticeRows: View {
    let files: [BrowserDownloadHeldStore.File]
    let onShare: (UUID) -> Void

    var body: some View {
        ForEach(files) { file in
            row(file)
        }
    }

    private func row(_ file: BrowserDownloadHeldStore.File) -> some View {
        let text = Self.text(for: file)
        return HStack(spacing: 8) {
            Image(systemName: text.systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(text.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(text.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 0)
            if file.isProcessing {
                ProgressView()
                    .padding(.trailing, 8)
            } else {
                Button(text.action) { perform(file) }
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .fixedSize()
                    .accessibilityLabel(Text("\(text.action): \(text.title)"))
                Button {
                    BrowserDownloadHeldStore.shared.discard(id: file.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Bỏ file \(file.fileName)"))
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .hubSheetPanelRow()
    }

    private func perform(_ file: BrowserDownloadHeldStore.File) {
        if case .share = file.kind {
            onShare(file.id)
        } else {
            BrowserDownloadProcessor.shared.performHeldFile(id: file.id)
        }
    }

    private struct RowText {
        let systemImage: String
        let title: String
        let detail: String
        let action: String
    }

    private static func text(for file: BrowserDownloadHeldStore.File) -> RowText {
        let source = "Tải xong từ trình duyệt"
        switch file.kind {
        case .extensionZip(let preview):
            let detail = preview.installedVersion.map { "Thay bản v\($0) bằng v\(preview.version) · \(preview.packageId)" }
                ?? "v\(preview.version) · \(preview.packageId)"
            return RowText(
                systemImage: "puzzlepiece.extension", title: "Cài tiện ích \(preview.name)?", detail: detail, action: "Cài"
            )
        case .voice(let name, let replacesExisting):
            return RowText(
                systemImage: "waveform", title: "Nhập giọng \(name)?",
                detail: replacesExisting ? "Thay giọng tự nhập cùng tên đang có" : source, action: "Nhập"
            )
        case .backup:
            return RowText(
                systemImage: "arrow.triangle.2.circlepath", title: "Thêm bản sao lưu này?", detail: file.fileName,
                action: "Thêm"
            )
        case .share:
            return RowText(
                systemImage: "doc", title: file.fileName,
                detail: "\(source) · \(BrowserDownloadSession.sizeText(file.byteCount))", action: "Lưu"
            )
        }
    }
}
