import Foundation

/// File mô hình đoán tên Latin (`translit_latin.json`, ~155 KB) của Lọc name local: ghim trên kho dữ liệu app
/// (`AppDataRepository`, thư mục `name-filter/lac/` cạnh model LAC — 1.3.1256; trước là thư mục `lac/` của dataset
/// `raikiri1498/vietpharse` @ `0df8c84a`, file trùng từng byte), sinh bằng `Tools/lac-export/export_translit.py` từ VP của
/// anh Bửu. Ghim **commit + sha256 + kích thước** như `LACModelMirror` — đổi file trong kho ⇒ đổi cả ba hằng.
///
/// Trên máy: `Application Support/translate/LAC/translit_latin.json` (cách tải / lưu chung ở `LACPinnedFile`). Chỉ tải khi
/// truyện bật "Ưu tiên tên Latin" mà máy chưa có file đúng sha — lúc lọc, lúc trang đầu cập nhật gói tạm
/// (`LocalNameFilterDraftRefresher`) hoặc lúc màn duyệt ghép lại nghĩa sau khi thêm đuôi (`LocalNameFilterReviewSuffixContext`).
enum LocalNameFilterLatinModelStore {
    static let revision = LACModelMirror.revision
    static let fileName = "translit_latin.json"
    static let sha256 = "787ad58e5af1838f1ad9a7119a6329c7c7d7802fa8f81751b167537ff5ebaf60"
    static let byteCount: Int64 = 154_787
    /// Tải lần đầu là việc nhỏ: hết hạn sớm để lượt lọc không đứng chờ lâu khi mạng hỏng.
    static let downloadSession = LACPinnedFile.session(timeout: 30)

    static let file = LACPinnedFile(
        fileName: fileName, directory: LACModelMirror.directory, revision: revision, sha256: sha256,
        byteCount: byteCount, label: "mô hình đoán tên Latin"
    )

    static var url: URL? { file.url }

    /// Nội dung file đã kiểm (kích thước + sha256): đọc trên máy, thiếu / lệch ⇒ tải về rồi ghi lại. Ném
    /// `LACModelError.downloadFailed` / `.invalidFiles`, hoặc `CancellationError`.
    static func loadData(session: URLSession = downloadSession) async throws -> Data {
        try await file.loadData(session: session)
    }
}
