import Foundation

/// Giọng của trình đọc **vtts Việt–Anh (Offline)**:
/// - **Có sẵn trong app**: chỉ `nu-10` bản M của release vtts, lưu sẵn trong repo (`Vendor/vtts/assets/vtts`) và đóng vào
///   IPA (thư mục `vtts/` của bundle). Không tải / xoá: chỉ chọn.
/// - **Tải thêm** (1.3.1304, anh Bửu: "bỏ giọng nữ mới … và giọng nam song ngữ vi-en mới nhất … lên repo data hugging face
///   chung và chỗ tải vào trình chọn giọng tương tự vieneu", "ngọc huyền cũng đưa vào kho luôn, trong app chỉ còn 1 giọng
///   nữ 10"): `nu-en` (release v0.13.0), `nam-1` (release v0.11.0 — gỡ khỏi app ở 1.3.1135, nay tải được) và Ngọc Huyền
///   (FreeBook tự train, đóng trong app 1.3.1044 – 1.3.1303) nằm ở `tts/vtts/` của kho `AppDataRepository`, ghim commit
///   `downloadRevision` + sha256 + kích thước; tải về `FreeBook/TTS/VttsDownloads/` (`VttsVoiceDownloadRepository`).
///   Giọng `google-dich` (tự train, 1.3.1046) gỡ ở 1.3.1135, không đưa lên kho.
/// - **Tự nhập** (1.3.1043): file `.vtts` người dùng chọn từ Tệp, chép vào `FreeBook/TTS/Vtts/`
///   (`VttsImportedVoiceRepository`).
///
/// `id` là giá trị lưu trong cài đặt (`vttsVoice`) và là tham số `voice` của `LocalTTSEngine` (`VttsTTSService`) — đổi id
/// của giọng có sẵn / tải thêm là mất lựa chọn đã lưu (Ngọc Huyền giữ id `ngoc-huyen` khi chuyển sang tải thêm). Giọng tự
/// nhập: `file:<tên file>`. Id lạ (giọng của trình đọc khác lọt sang, dữ liệu cũ, file tự nhập đã xoá) ⇒ `resolve` trả giọng
/// mặc định.
struct VttsVoice: Hashable, Identifiable, Sendable {
    enum Source: Hashable, Sendable {
        /// Tên file model trong thư mục `vtts` của bundle — giọng của release giữ đúng tên upstream
        /// (`Scripts/ci/check_vtts_assets.sh` kiểm SHA256 theo tên này với `SHA256SUMS` của release).
        case bundled(fileName: String)
        /// Giọng tải thêm từ kho dữ liệu: file ghim ở `tts/vtts/<fileName>` của commit `downloadRevision`.
        case downloadable(Download)
        /// Tên file trong `FreeBook/TTS/Vtts/` (luôn đuôi `.vtts`).
        case imported(fileName: String)
    }

    /// File của một giọng tải thêm. Đổi nội dung file ⇒ phải đổi **tên** file (và commit ghim): máy đã tải chỉ kiểm tên
    /// file có trên đĩa, không băm lại mỗi lần đọc.
    struct Download: Hashable, Sendable {
        /// Tên file trong `tts/vtts/` của kho và trong `FreeBook/TTS/VttsDownloads/` trên máy (giữ đúng tên upstream).
        let fileName: String
        /// sha256 (hex thường) — khớp `tts/vtts/SHA256SUMS` của kho.
        let sha256: String
        let byteCount: Int64
    }

    let id: String
    /// Tên hiện ở Picker / sheet Giọng đọc.
    let displayName: String
    let source: Source
    /// Mức tăng âm lượng (dB) cho đoạn quá ngắn để đo (`VttsLoudness`): chênh lệch giữa mốc −14 dBFS và mức RMS lúc có
    /// tiếng **sau bước chỉnh tiếng** đo trên đoạn truyện dài của CI (1.3.1036: `nu-10` −24,7, `nam-1` −21,0 dBFS), làm
    /// tròn xuống nửa dB. Giọng chưa đo ⇒ `importedLoudnessGainDb`.
    let defaultLoudnessGainDb: Float
    /// Ghi nguồn dữ liệu train mà giấy phép bắt buộc — thay dòng phụ của hàng giọng (`rowDetail`). `nil` = giọng của
    /// release vtts (Apache-2.0, ghi ở `Vendor/vtts/THIRD_PARTY_NOTICES.md`) và giọng tự nhập.
    let credit: String?

    /// File của release vtts `v0.11.0` (1.3.1052). `nu-10` M là model v0.9.1: giai đoạn joint 80k bước thay 20k — upstream
    /// đo UTMOS vi 2,73 → 3,11, bớt lớp ồn "buzzy" của bản 20k; cùng kiến trúc / bộ token. Mức tăng 10,5 đo trên bản
    /// v0.4, chưa đo lại.
    static let nu10 = VttsVoice(
        id: "nu-10", displayName: "Nữ · nu-10",
        source: .bundled(fileName: "vtts-vien-nu10-m-v0.11.q8.vtts"), defaultLoudnessGainDb: 10.5, credit: nil
    )
    /// Giọng `nu-en` của release vtts `v0.13.0` (Apache-2.0 — release cuối trước khi model đổi sang giấy phép phi thương
    /// mại ở v0.14.0): Việt + tiếng Anh giọng bản ngữ, cùng kiến trúc / bộ token `vi-en` với `nu-10` (đã so 33 tham số + 122
    /// tensor của header với runtime ghim `Vendor/vtts/VTTS_COMMIT.txt`). Mức tăng chưa đo ⇒ mức giọng tự nhập.
    static let nuEn = VttsVoice(
        id: "nu-en", displayName: "Nữ · nu-en",
        source: .downloadable(Download(
            fileName: "vtts-vien-nuen-m-v0.13.q8.vtts",
            sha256: "5a363e2f1f80f730b1d458a4a1583b6b35448390d93f3ab0077a7b81bf1c3591", byteCount: 2_580_320
        )),
        defaultLoudnessGainDb: importedLoudnessGainDb, credit: nil
    )
    /// Giọng nam Việt–Anh mới nhất của upstream (release `v0.11.0`; v0.12 – v0.14 không có bản nam vi-en mới), nguyên từng
    /// byte như bản đóng trong app 1.3.1052 – 1.3.1134. Mức tăng 7,0 = mốc −14 − (−21,0) đo ở 1.3.1036.
    static let nam1 = VttsVoice(
        id: "nam-1", displayName: "Nam · nam-1",
        source: .downloadable(Download(
            fileName: "vtts-vien-nam1-m-v0.11.q8.vtts",
            sha256: "257e3c4ae6e10c192a73b62792ee42dfd9d785e20179fae84954a786543a7eaf", byteCount: 2_580_320
        )),
        defaultLoudnessGainDb: 7.0, credit: nil
    )
    /// Giọng FreeBook tự train (1.3.1044, anh Bửu: "Sao ko tích hợp trực tiếp vào app, giọng hợp lệ mà"; tải thêm từ
    /// 1.3.1304): bản M chưng cất từ thầy VITS train trên dataset `pnnbao-ump/ngochuyen_voice` (**CC BY-NC 4.0** ⇒ ghi nguồn
    /// ở dòng phụ, app không thu phí) + câu Anh / câu trộn nhân bản bằng VoxCPM2 (Apache-2.0). Bản chưng cất joint **80k**
    /// bước của lượt Kaggle `vtts-k6` (1.3.1131; UTMOS tiếng Việt 2,28 → 2,62 so với bản k4). Mức tăng đo trên 6 câu mẫu
    /// của bản k4 (−22,0 dBFS sau bước chỉnh tiếng), **chưa đo lại** trên bản k6.
    static let ngocHuyen = VttsVoice(
        id: "ngoc-huyen", displayName: "Nữ · Ngọc Huyền",
        source: .downloadable(Download(
            fileName: "vtts-ngochuyen-m-k6.q8.vtts",
            sha256: "b98851c847965987c985a5c1dbb5e35e13dcee4fe62a8556fbb3e4f95940c014", byteCount: 2_580_320
        )),
        defaultLoudnessGainDb: 7.5, credit: "pnnbao-ump · CC BY-NC 4.0"
    )

    /// Giọng đóng sẵn trong app, theo thứ tự hiện.
    static let bundled: [VttsVoice] = [.nu10]
    /// Giọng tải thêm, theo thứ tự hiện (mục "Tải thêm" của sheet chọn giọng).
    static let downloadable: [VttsVoice] = [.nuEn, .nam1, .ngocHuyen]
    static let defaultVoice: VttsVoice = .nu10

    /// Commit của kho `AppDataRepository` chứa `tts/vtts/` (README + `SHA256SUMS` + `LICENSE` / `NOTICE` của vtts).
    static var downloadRevision: String { AppDataManifest.revision(["tts", "vtts"]) }
    static let downloadDirectory = "tts/vtts"

    /// Tiền tố id của giọng tự nhập.
    static let importedIdPrefix = "file:"
    /// Đuôi file model vtts.
    static let fileExtension = "vtts"
    /// Mức tăng cho đoạn ngắn của giọng chưa đo (tự nhập, `nu-en`) — giữa hai giọng đã đo.
    static let importedLoudnessGainDb: Float = 9

    var isImported: Bool {
        if case .imported = source { return true }
        return false
    }

    var isBundled: Bool {
        if case .bundled = source { return true }
        return false
    }

    /// Thông tin tải của giọng tải thêm; `nil` với giọng có sẵn / tự nhập.
    var download: Download? {
        if case .downloadable(let download) = source { return download }
        return nil
    }

    /// Tên file model (trong bundle, thư mục giọng tải thêm hoặc thư mục giọng tự nhập) — cho log.
    var fileName: String {
        switch source {
        case .bundled(let name), .imported(let name): return name
        case .downloadable(let download): return download.fileName
        }
    }

    /// URL tải (ghim commit) của giọng tải thêm.
    var downloadURL: URL? {
        guard let download else { return nil }
        return AppDataRepository.url(path: "\(Self.downloadDirectory)/\(download.fileName)", revision: Self.downloadRevision)
    }

    /// Dòng phụ mặc định của hàng giọng có sẵn / tải thêm: ngôn ngữ đọc được + dung lượng model (2 580 320 byte mỗi giọng).
    /// Giọng tự nhập dựng dòng phụ theo dung lượng đo trên đĩa (`VttsImportedVoiceRepository.sizeText`).
    static let bundledDetail = "Việt + Anh · 2,6 MB"

    /// Dòng phụ của hàng giọng có sẵn / tải thêm trong sheet chọn giọng: ghi nguồn nếu có (dòng phụ chỉ một dòng ⇒ thay
    /// hẳn, nối thêm sẽ bị cắt mất phần giấy phép), không thì `bundledDetail`.
    var rowDetail: String {
        credit ?? Self.bundledDetail
    }

    /// Giọng tự nhập ứng với file `fileName` (đã có đuôi `.vtts`): tên hiện = tên file bỏ đuôi.
    static func imported(fileName: String) -> VttsVoice {
        let name = (fileName as NSString).deletingPathExtension
        return VttsVoice(
            id: importedIdPrefix + fileName,
            displayName: name.isEmpty ? fileName : name,
            source: .imported(fileName: fileName),
            defaultLoudnessGainDb: importedLoudnessGainDb,
            credit: nil
        )
    }

    /// Giọng ứng với id đã lưu: giọng có sẵn ⇒ giọng tải thêm (**kể cả chưa tải** — giữ lựa chọn, sheet chọn giọng hiện ⬇)
    /// ⇒ giọng tự nhập còn file trên máy ⇒ giọng mặc định. Chỉ `stat` một file ⇒ gọi được ở mọi luồng. Chỗ **tổng hợp**
    /// dùng `resolvePlayable`.
    static func resolve(_ id: String) -> VttsVoice {
        if let match = bundled.first(where: { $0.id == id }) { return match }
        if let match = downloadable.first(where: { $0.id == id }) { return match }
        if id.hasPrefix(importedIdPrefix) {
            let fileName = String(id.dropFirst(importedIdPrefix.count))
            if VttsImportedVoiceRepository.fileExists(fileName: fileName) { return imported(fileName: fileName) }
        }
        return defaultVoice
    }

    /// Giọng thật sự đọc: như `resolve`, nhưng giọng tải thêm chưa có file trên máy (vd máy đang chọn Ngọc Huyền khi giọng
    /// này rời IPA, hoặc file đã xoá) ⇒ giọng mặc định — đọc tiếp được thay vì dừng phiên vì lỗi nạp.
    static func resolvePlayable(_ id: String) -> VttsVoice {
        let voice = resolve(id)
        guard voice.download != nil, !VttsVoiceDownloadRepository.isInstalled(voice) else { return voice }
        return defaultVoice
    }
}
