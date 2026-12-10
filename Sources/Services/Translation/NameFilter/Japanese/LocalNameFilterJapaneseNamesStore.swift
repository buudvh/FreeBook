import Foundation

/// File bảng tên Nhật (`NameFilterJapaneseNames.json`, ~1 MB, định dạng 1 — `LocalNameFilterJapaneseNames.parse`) của công
/// tắc "Ưu tiên tên Nhật": từ 1.3.1256 **không đóng trong app** nữa (anh Bửu 2026-12-10, giảm dung lượng IPA — việc đã hoãn
/// ngày 2026-12-01) mà ghim trên kho dữ liệu app (`AppDataRepository`, thư mục `name-filter/`; `LACPinnedFile`: commit +
/// sha256 + kích thước, lưu ở `translate/LAC/NameFilterJapaneseNames.json`). Sinh bằng `Tools/lac-export/export_jp_names.py`
/// (lớp A / B / C) rồi `Tools/lac-export/extend_jp_names.py` (lớp A2: gói Name anime của anh). Chỉ tải khi cần lần đầu: lượt
/// lọc / gói tạm / màn duyệt của truyện bật "Ưu tiên tên Nhật", nút Nhật của màn Sửa từ (`LocalNameFilterJapaneseNamesGate`).
enum LocalNameFilterJapaneseNamesStore {
    static let revision = LACModelMirror.revision
    static let fileName = "NameFilterJapaneseNames.json"
    /// Bảng A + B + C + A2 sinh 2026-12-01 (bản từng đóng trong app ở `Sources/Resources/Translation/`).
    static let sha256 = "25b0d50c8a66398d92ece2ce397c136c15330d678f67f35aa6a969446a983bb1"
    static let byteCount: Int64 = 1_026_440
    /// ~1 MB: hạn rộng hơn mô hình Latin một chút.
    static let downloadSession = LACPinnedFile.session(timeout: 45)

    static let file = LACPinnedFile(
        fileName: fileName, directory: "name-filter", revision: revision, sha256: sha256, byteCount: byteCount,
        label: "bảng tên Nhật"
    )

    /// Nội dung file đã kiểm (kích thước + sha256): đọc trên máy, thiếu / lệch ⇒ tải về rồi ghi lại. Ném
    /// `LACModelError.downloadFailed` / `.invalidFiles`, hoặc `CancellationError`.
    static func loadData(session: URLSession = downloadSession) async throws -> Data {
        try await file.loadData(session: session)
    }
}
