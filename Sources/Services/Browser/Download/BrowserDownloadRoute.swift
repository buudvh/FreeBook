import Foundation

/// File trình duyệt tải về đi đâu — chỉ theo đuôi file (và vài byte cuối của zip), không đọc nội dung.
///
/// - `.txt` luôn là truyện (dù trang gửi kèm MIME gì).
/// - `.vtts` ⇒ nhập giọng vtts; `.fbbackup` / `.fbmanifest` ⇒ bản sao lưu của app.
/// - `.zip` có chuỗi `plugin.json` ở danh mục cuối file ⇒ thử cài tiện ích (lỗi "thiếu plugin.json" thì người xử lý lùi
///   về Kệ); không có ⇒ Kệ (truyện tranh / phim như nút nhập của Kệ). Dò zip đọc tới 4 MB cuối file ⇒ `classify` gọi
///   ngoài main.
/// - Định dạng nhập được ở Kệ (epub, html, mobi, docx, fb2, pdf, cbz, mp4, mov, m4v…) ⇒ Kệ.
/// - Còn lại (kể cả `.json`) ⇒ bảng chia sẻ của hệ thống.
enum BrowserDownloadRoute: Equatable {
    case shelf
    case extensionZip
    case vttsVoice
    case backup
    case share

    static func classify(fileURL: URL) -> BrowserDownloadRoute {
        let ext = fileURL.pathExtension.lowercased()
        switch ext {
        case "txt":
            return .shelf
        case VttsVoice.fileExtension:
            return .vttsVoice
        case BackupPaths.fileExtension, BackupMultipartArchive.manifestExtension:
            return .backup
        case "zip":
            return ExtensionZipImporter.mayContainManifest(zipAt: fileURL) ? .extensionZip : .shelf
        default:
            break
        }
        if BookImportFormat.detect(fileNameOnly: fileURL.lastPathComponent) != nil { return .shelf }
        if LocalMediaImportRoute.videoExtensions.contains(ext) || LocalMediaImportRoute.comicExtensions.contains(ext) {
            return .shelf
        }
        return .share
    }
}
