import Foundation

/// Ghi một mục `từ gốc = cách đọc` vào **các** từ điển phiên âm người dùng tích ở popup Lưu của `AddWordSheet`.
///
/// Từ 1.3.1211 (anh Bửu: "popup lưu phiên âm, cho chọn nhiều option", "thêm từ điển phiên âm cho riêng mỗi tts") đích là
/// **tập** `Target`: sáu từ điển offline (NghiTTS, VieNeu-TTS, vtts, ViPocket, VietTiny, DongLao) + từ điển riêng của Siri / từng TTS tiện ích
/// (`TTSToolPhoneticDictionary`). Thay enum `Destination` một đích / "tất cả" cũ.
enum PhoneticDictionaryWriter {
    /// Một từ điển phiên âm.
    enum Target: Hashable, Sendable {
        case nghiTTS
        case vieNeu
        case vtts
        case viPocket
        case vietTiny
        case dongLao
        /// Từ điển riêng của trình đọc `system` / `packageId` của TTS tiện ích.
        case tool(String)
    }

    /// Kết quả ghi **thực tế** — có thể chỉ ghi được một phần.
    struct Result: Sendable {
        /// Tên từ điển đã ghi được, theo thứ tự đích.
        let writtenNames: [String]
        let wroteNghiTTS: Bool

        var isSuccess: Bool { !writtenNames.isEmpty }

        /// Câu thông báo phản ánh **đúng** từ điển đã ghi được, để Toast không báo thành công khi thực tế chỉ ghi được một
        /// phần.
        func message(for key: String) -> String {
            switch writtenNames.count {
            case 0: return "Không thêm được phiên âm: \(key)"
            case 1: return "Đã thêm phiên âm \(writtenNames[0]): \(key)"
            default: return "Đã thêm phiên âm vào \(writtenNames.joined(separator: ", ")): \(key)"
            }
        }
    }

    /// Ghi `key=value` vào từng đích của `targets` (thứ tự: NghiTTS, VieNeu-TTS, vtts, ViPocket, VietTiny, DongLao, rồi trình đọc khác theo tên).
    ///
    /// Lỗi của từng từ điển được bắt **riêng**: gộp vào một `do/catch` là mất một phần kết quả mà không có dấu hiệu nào.
    /// Không log giá trị `key` (nội dung người dùng nhập).
    @discardableResult
    static func write(key: String, value: String, targets: Set<Target>) async -> Result {
        var names: [String] = []
        var wroteNghiTTS = false

        if targets.contains(.nghiTTS) {
            do {
                try await TextPreprocessor.shared.updateWord(key: key, value: value)
                names.append("NghiTTS")
                wroteNghiTTS = true
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển NghiTTS: \(error.localizedDescription)")
            }
        }

        if targets.contains(.vieNeu) {
            do {
                try await VieNeuJapaneseDictionary.shared.update(key: key, value: value)
                names.append("VieNeu-TTS")
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển VieNeu-TTS: \(error.localizedDescription)")
            }
        }

        if targets.contains(.vtts) {
            do {
                try await VttsPhoneticDictionary.shared.update(key: key, value: value)
                names.append("vtts")
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển vtts: \(error.localizedDescription)")
            }
        }

        if targets.contains(.viPocket) {
            do {
                try await ViPocketPhoneticDictionary.shared.update(key: key, value: value)
                names.append("ViPocket")
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển ViPocket: \(error.localizedDescription)")
            }
        }

        if targets.contains(.vietTiny) {
            do {
                try await VietTinyPhoneticDictionary.shared.update(key: key, value: value)
                names.append("VietTiny")
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển VietTiny: \(error.localizedDescription)")
            }
        }

        if targets.contains(.dongLao) {
            do {
                try await DongLaoPhoneticDictionary.shared.update(key: key, value: value)
                names.append("DongLao")
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển DongLao: \(error.localizedDescription)")
            }
        }

        let tools = targets.compactMap { target -> String? in
            if case .tool(let tool) = target { return tool }
            return nil
        }
        for tool in tools.sorted() {
            let name = TTSToolPhoneticDictionary.displayName(forTool: tool)
            do {
                try TTSToolPhoneticDictionary.shared.update(tool: tool, key: key, value: value)
                names.append(name)
            } catch {
                AppLogger.shared.log("❌ [PhoneticDictionaryWriter] Lỗi ghi từ điển phiên âm \(tool): \(error.localizedDescription)")
            }
        }

        return Result(writtenNames: names, wroteNghiTTS: wroteNghiTTS)
    }
}
