import Foundation

/// Catalog **40 giọng preset** của DongLao-TTS v1 + bóc file embedding `.npy` của giọng.
///
/// Dữ liệu chép từ `presets.json` của repo gốc `DongLaoAI/donglao-tts` tại commit ghim
/// (kho dữ liệu app, `DongLaoModelStore.dataRevision`): chỉ giữ id / tên / giới / tuổi / cao độ cho UI —
/// `source`, `ref_text`, điểm UTMOS/WER/SIM không dùng nên không nhúng. Thứ tự giữ nguyên
/// file gốc (nữ trước, nam sau); giọng mặc định `lan-anh`.
///
/// File giọng là mảng NumPy float32 `[frames, 64]` (embedding prompt, tối đa 62 frame =
/// 5 s theo `dtts_max_voice_frames`; engine tự cắt nếu dài hơn). Tải lười từng giọng khi
/// chọn / nghe thử (`DongLaoModelClient.downloadVoice`), không tải cả 40 lúc cài model.
enum DongLaoVoiceCatalog {
    enum Gender: String, Sendable {
        case female
        case male

        var title: String { self == .female ? "Nữ" : "Nam" }
    }

    struct Voice: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let gender: Gender
        /// Nhóm tuổi nguyên văn `presets.json`: "Thiếu niên" / "Trẻ" / "Trung niên" / "Lớn tuổi".
        let age: String
        /// Cao độ nguyên văn `presets.json`: "Rất trầm" / "Trầm" / "Vừa" / "Cao".
        let pitch: String
        /// Giọng clone của người dùng (`DongLaoClonedVoiceStore`), không phải preset.
        var isCloned: Bool = false

        /// Nhãn phụ cho hàng chọn giọng, vd "Nữ · Trẻ · Vừa"; giọng clone là "Giọng clone".
        var subtitle: String { isCloned ? "Giọng clone" : "\(gender.title) · \(age) · \(pitch)" }
    }

    static let voices: [Voice] = [
        .init(id: "nhu-ai", name: "Như Ái", gender: .female, age: "Trẻ", pitch: "Vừa"),
        .init(id: "lan-anh", name: "Lan Anh", gender: .female, age: "Trẻ", pitch: "Vừa"),
        .init(id: "thu-ha", name: "Thu Hà", gender: .female, age: "Trẻ", pitch: "Vừa"),
        .init(id: "minh-thu", name: "Minh Thư", gender: .female, age: "Trẻ", pitch: "Vừa"),
        .init(id: "bao-ngoc", name: "Bảo Ngọc", gender: .female, age: "Trẻ", pitch: "Trầm"),
        .init(id: "khanh-linh", name: "Khánh Linh", gender: .female, age: "Trẻ", pitch: "Vừa"),
        .init(id: "thanh-huong", name: "Thanh Hương", gender: .female, age: "Trung niên", pitch: "Vừa"),
        .init(id: "ngoc-mai", name: "Ngọc Mai", gender: .female, age: "Trung niên", pitch: "Trầm"),
        .init(id: "thanh-truc", name: "Thanh Trúc", gender: .female, age: "Trung niên", pitch: "Vừa"),
        .init(id: "phuong-thao", name: "Phương Thảo", gender: .female, age: "Trung niên", pitch: "Vừa"),
        .init(id: "dieu-linh", name: "Diệu Linh", gender: .female, age: "Trung niên", pitch: "Trầm"),
        .init(id: "quynh-chi", name: "Quỳnh Chi", gender: .female, age: "Trung niên", pitch: "Trầm"),
        .init(id: "hai-yen", name: "Hải Yến", gender: .female, age: "Lớn tuổi", pitch: "Vừa"),
        .init(id: "my-duyen", name: "Mỹ Duyên", gender: .female, age: "Lớn tuổi", pitch: "Vừa"),
        .init(id: "kim-ngan", name: "Kim Ngân", gender: .female, age: "Lớn tuổi", pitch: "Vừa"),
        .init(id: "thuy-duong", name: "Thùy Dương", gender: .female, age: "Lớn tuổi", pitch: "Cao"),
        .init(id: "bich-hanh", name: "Bích Hạnh", gender: .female, age: "Thiếu niên", pitch: "Vừa"),
        .init(id: "cam-tu", name: "Cẩm Tú", gender: .female, age: "Thiếu niên", pitch: "Trầm"),
        .init(id: "dan-thanh", name: "Đan Thanh", gender: .female, age: "Thiếu niên", pitch: "Vừa"),
        .init(id: "gia-han", name: "Gia Hân", gender: .female, age: "Thiếu niên", pitch: "Vừa"),
        .init(id: "hoang-nam", name: "Hoàng Nam", gender: .male, age: "Trẻ", pitch: "Trầm"),
        .init(id: "minh-quan", name: "Minh Quân", gender: .male, age: "Trẻ", pitch: "Trầm"),
        .init(id: "duc-anh", name: "Đức Anh", gender: .male, age: "Trẻ", pitch: "Vừa"),
        .init(id: "quang-huy", name: "Quang Huy", gender: .male, age: "Trẻ", pitch: "Vừa"),
        .init(id: "tuan-kiet", name: "Tuấn Kiệt", gender: .male, age: "Trẻ", pitch: "Trầm"),
        .init(id: "gia-bao", name: "Gia Bảo", gender: .male, age: "Trẻ", pitch: "Trầm"),
        .init(id: "thanh-dat", name: "Thành Đạt", gender: .male, age: "Trung niên", pitch: "Vừa"),
        .init(id: "van-long", name: "Văn Long", gender: .male, age: "Trung niên", pitch: "Trầm"),
        .init(id: "huu-phuoc", name: "Hữu Phước", gender: .male, age: "Trung niên", pitch: "Vừa"),
        .init(id: "anh-khoa", name: "Anh Khoa", gender: .male, age: "Trung niên", pitch: "Rất trầm"),
        .init(id: "bao-long", name: "Bảo Long", gender: .male, age: "Trung niên", pitch: "Vừa"),
        .init(id: "cong-danh", name: "Công Danh", gender: .male, age: "Trung niên", pitch: "Vừa"),
        .init(id: "duy-khanh", name: "Duy Khánh", gender: .male, age: "Lớn tuổi", pitch: "Trầm"),
        .init(id: "hai-dang", name: "Hải Đăng", gender: .male, age: "Lớn tuổi", pitch: "Rất trầm"),
        .init(id: "khoi-nguyen", name: "Khôi Nguyên", gender: .male, age: "Lớn tuổi", pitch: "Vừa"),
        .init(id: "nhat-minh", name: "Nhật Minh", gender: .male, age: "Lớn tuổi", pitch: "Rất trầm"),
        .init(id: "phuc-thinh", name: "Phúc Thịnh", gender: .male, age: "Thiếu niên", pitch: "Vừa"),
        .init(id: "quoc-binh", name: "Quốc Bình", gender: .male, age: "Thiếu niên", pitch: "Trầm"),
        .init(id: "tan-phat", name: "Tấn Phát", gender: .male, age: "Thiếu niên", pitch: "Rất trầm"),
        .init(id: "trong-nghia", name: "Trọng Nghĩa", gender: .male, age: "Thiếu niên", pitch: "Rất trầm"),
    ]

    /// Tra giọng theo id — cả preset lẫn giọng clone, để chọn / thử / dự phòng /
    /// tóm tắt giọng dùng chung một đường.
    static func voice(id: String) -> Voice? {
        voices.first { $0.id == id }
            ?? DongLaoClonedVoiceStore.voices().first { $0.id == id }
    }

    /// Id hợp lệ hoá: id lạ / rỗng ⇒ giọng mặc định, không để engine nhận id không có file.
    static func resolvedVoiceID(_ id: String) -> String {
        voice(id: id) != nil ? id : DongLaoModelStore.defaultVoiceID
    }

    // MARK: - Bóc file .npy

    /// Embedding giọng đã bóc: `samples` row-major `[frames, 64]` đúng bố cục `dtts_stream`.
    struct Embedding: Sendable {
        let frames: Int
        let samples: [Float]
    }

    /// Kiểm + bóc header NumPy `.npy` tối thiểu rồi trả embedding; hỏng ⇒ `nil`.
    ///
    /// Kiểm đủ để không đưa rác vào engine: magic `\x93NUMPY`, version 1–3, header dict có
    /// `'descr': '<f4'`, `'shape': (frames, 64)`, và phần dữ liệu đúng `frames * 64 * 4`
    /// byte (file gốc header đệm tròn 128 byte, nhưng không dựa vào con số đó — đọc độ dài
    /// header thật). Giá trị phải hữu hạn (NaN/Inf ⇒ file hỏng).
    ///
    /// **Cả 40 file preset gốc là `'fortran_order': True`** (kiểm trên file thật
    /// 2026-12-18) — dữ liệu xếp theo cột, phần tử `(frame, dim)` nằm ở
    /// `dim * frames + frame`. `dtts_stream` ăn row-major `[frames, 64]` nên phải
    /// transpose ở đây; bỏ qua là giọng thành rác mà không lỗi nào nổ.
    static func parseVoiceEmbedding(_ data: Data) -> Embedding? {
        let bytes = [UInt8](data)
        guard bytes.count > 10,
              bytes[0] == 0x93, Array(bytes[1..<6]) == Array("NUMPY".utf8) else { return nil }
        let major = bytes[6]
        let headerLength: Int
        let headerStart: Int
        switch major {
        case 1:
            headerLength = Int(bytes[8]) | (Int(bytes[9]) << 8)
            headerStart = 10
        case 2, 3:
            guard bytes.count > 12 else { return nil }
            headerLength = Int(bytes[8]) | (Int(bytes[9]) << 8)
                | (Int(bytes[10]) << 16) | (Int(bytes[11]) << 24)
            headerStart = 12
        default:
            return nil
        }
        let dataStart = headerStart + headerLength
        guard headerLength > 0, dataStart < bytes.count,
              let header = String(bytes: bytes[headerStart..<dataStart], encoding: .utf8),
              header.contains("'<f4'") || header.contains("\"<f4\""),
              let frames = parseShapeFrames(header) else { return nil }
        let isFortranOrder = header.contains("'fortran_order': True")
        let expectedBytes = frames * DongLaoModelStore.voiceDim * MemoryLayout<Float>.size
        guard frames > 0, bytes.count - dataStart == expectedBytes else { return nil }
        var stored = [Float](repeating: 0, count: frames * DongLaoModelStore.voiceDim)
        _ = stored.withUnsafeMutableBytes { buffer in
            data.copyBytes(to: buffer, from: dataStart..<dataStart + expectedBytes)
        }
        guard stored.allSatisfy({ $0.isFinite }) else { return nil }
        guard isFortranOrder else { return Embedding(frames: frames, samples: stored) }
        var samples = [Float](repeating: 0, count: stored.count)
        for frame in 0..<frames {
            for dim in 0..<DongLaoModelStore.voiceDim {
                samples[frame * DongLaoModelStore.voiceDim + dim] = stored[dim * frames + frame]
            }
        }
        return Embedding(frames: frames, samples: samples)
    }

    /// `'shape': (62, 64)` ⇒ 62; chiều thứ hai phải đúng `voiceDim`, một chiều ⇒ `nil`.
    private static func parseShapeFrames(_ header: String) -> Int? {
        guard let shapeRange = header.range(of: "'shape':"),
              let open = header[shapeRange.upperBound...].firstIndex(of: "("),
              let close = header[open...].firstIndex(of: ")") else { return nil }
        let parts = header[header.index(after: open)..<close]
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard parts.count == 2,
              let frames = Int(parts[0]),
              Int(parts[1]) == DongLaoModelStore.voiceDim else { return nil }
        return frames
    }
}
