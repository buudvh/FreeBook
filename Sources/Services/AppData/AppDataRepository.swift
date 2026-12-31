import Foundation

/// Kho Hugging Face **duy nhất** chứa dữ liệu app tải về (1.3.1256, anh Bửu 2026-12-10: "chuyển tất cả dữ liệu của app và
/// repo mới này", "sau này lưu dữ liệu mới vào repo này"): `raikiri1498/TangCongCacData` (kiểu model, công khai; bản làm
/// việc trên máy anh ở `D:\Study\TangCongCacData`). Bố cục theo chức năng (README của kho):
/// - `tts/nghitts/` — giọng + thư viện phiên âm NghiTTS, từ điển tiếng Nhật của VieNeu (bản sao `raikiri1498/nghitts`)
/// - `tts/vieneu/` — VieNeu Nano / Turbo / Core ML / nano-static (bản sao `raikiri1498/VieNeu-TTS`)
/// - `tts/vipocket/` — model ViPocket v2 fp16 (1.3.1408)
/// - `tts/viettiny/` — bundle zip 24 giọng VietTiny-TTS v0.6.1 (~7,0 MB)
/// - `tts/donglao/` — model q8_0 + giọng preset + encoder clone (weights cắt 8 phần) + gói decoder Core ML DongLao
/// - `tts/music/` — nhạc nền và tiếng môi trường (`TTSMusicTrack`)
/// - `translate/` — VietPhrase, Phiên âm, Pronouns, bộ rule dịch nhanh mặc định (bản sao `datasets/raikiri1498/vietpharse`)
/// - `name-filter/lac/` — model LAC + mô hình đoán tên Latin; `name-filter/` — bảng tên Nhật
///
/// Ba kho cũ giữ nguyên cho bản app đã cài (file chép nguyên từng byte ⇒ máy đã tải không phải tải lại). Dữ liệu mới chỉ
/// thêm vào kho này; chỗ nào ghim commit thì ghim commit **của kho này** (kèm sha256 như cũ).
enum AppDataRepository {
    static var id: String { AppDataManifest.repositoryId }

    /// `https://huggingface.co/<id>/resolve/<revision>/<path>` — `revision` = commit (ghim) hoặc `main`; `path` tương đối gốc
    /// kho, không mã hoá (`URL(string:)` nhận đường dẫn ASCII; tên có dấu cách / chữ Việt thì dựng bằng
    /// `appendingPathComponent` từ `baseURL`).
    static func url(path: String, revision: String = "main") -> URL? {
        URL(string: "https://huggingface.co/\(id)/resolve/\(revision)/\(path)")
    }

    /// Thư mục `directory` (không có `/` cuối) ở `revision` — để ghép tiếp bằng `appendingPathComponent`.
    static func baseURL(directory: String, revision: String = "main") -> URL {
        URL(string: "https://huggingface.co/\(id)/resolve/\(revision)")!.appendingPathComponent(directory)
    }
}
