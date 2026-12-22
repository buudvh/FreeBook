import Foundation

/// Các file của **mô hình nhận tên NER** (BERT nhỏ tự train, Lọc name local — thêm địa danh / tổ chức cạnh LAC): ghim trên
/// kho dữ liệu app (`AppDataRepository`, thư mục `name-filter/ner/`) theo **commit + sha256 + kích thước** như
/// `LACPinnedFile`; commit ở `data-urls.json` (`nameFilterNer`). Sinh bằng workflow `ner-coreml.yml` (`Scripts/ner_coreml_export.py`,
/// bản bảng màu 8 bit — khớp 99 % span so với PyTorch fp32 trên 447 câu tự viết).
///
/// Trên máy (cùng thư mục `translate/LAC/` của `LACModelStore` ⇒ màn Dung lượng tính vào "Từ điển & dịch"):
/// - `ner.mlpackage/…` — gói Core ML tải về, **xoá ngay sau khi biên dịch** (`LocalNameFilterNERGate`);
/// - `ner-<8 ký tự sha trọng số>.mlmodelc` — bản đã biên dịch dùng lại các lượt sau;
/// - `ner_vocab.txt`, `ner_golden.json` — từ vựng (5.599 dòng, số dòng = id) và mẫu tự kiểm.
enum LocalNameFilterNERStore {
    static var revision: String { AppDataManifest.revision(["nameFilterNer"]) }
    static let directory = "name-filter/ner"
    static let packageName = "ner.mlpackage"
    static let vocabularyCount = 5_599
    /// Gói ~33 MB: hạn tổng dài hơn các file phụ khác.
    static let downloadSession = LACPinnedFile.session(timeout: 900)

    private static func pinned(_ name: String, _ bytes: Int64, _ sha: String, _ label: String) -> LACPinnedFile {
        LACPinnedFile(fileName: name, directory: directory, revision: revision, sha256: sha, byteCount: bytes, label: label)
    }

    static var manifestFile: LACPinnedFile {
        pinned("\(packageName)/Manifest.json", 617,
               "cadd65d75a4d03d5af6b5f69bfd5a883ed95f90b3e9b3942a845e20c4407a8b0", "gói model nhận tên (manifest)")
    }

    static var specificationFile: LACPinnedFile {
        pinned("\(packageName)/Data/com.apple.CoreML/model.mlmodel", 52_744,
               "420540ea5ea4cf3df416c074866f987098082365ae5f7c2dbcff1d9604821bd0", "gói model nhận tên (đặc tả)")
    }

    static let weightsSHA256 = "ab44adefcc6261bb912b139330424f42584f758f26d2c5edeeff181a2d54fd68"

    static var weightsFile: LACPinnedFile {
        pinned("\(packageName)/Data/com.apple.CoreML/weights/weight.bin", 33_212_096, weightsSHA256,
               "model nhận tên (trọng số ~33 MB)")
    }

    static var vocabularyFile: LACPinnedFile {
        pinned("ner_vocab.txt", 23_134, "cd8d123d379db2c2c2ffc8cd68e3aa83094aa5b2f2aa5874ec5d6f342e2ca9a0",
               "từ vựng model nhận tên")
    }

    static var goldenFile: LACPinnedFile {
        pinned("ner_golden.json", 17_823, "4f71583b581b72925e9c0f625c559bd851627d8b018adf74aeff1c631663c471",
               "mẫu tự kiểm model nhận tên")
    }

    /// Ba file của gói Core ML, thứ tự tải (trọng số cuối).
    static var packageFiles: [LACPinnedFile] { [manifestFile, specificationFile, weightsFile] }

    /// Tên thư mục bản đã biên dịch (đổi trọng số ⇒ đổi tên ⇒ bản cũ bị dọn).
    static var compiledName: String { "ner-\(weightsSHA256.prefix(8)).mlmodelc" }
}
