import Foundation

/// Gửi lại không kèm `temperature` khi model từ chối tham số này (1.3.1219).
///
/// Dòng model Claude mới bỏ tham số lấy mẫu: Opus 4.7 trở lên, Sonnet 5, Fable trả HTTP 400 "`temperature` is
/// deprecated for this model"; Sonnet / Haiku 5.5 từ chối giá trị khác mặc định. Model cũ (Opus 4.6, Haiku 4.5…) và
/// proxy kiểu Anthropic vẫn nhận ⇒ không ghi cứng danh sách model: cứ gửi, bị từ chối thì gửi lại ngay bằng **cùng
/// key** (không phải lỗi của key, không đổi key) và nhớ model đó trong phiên app để các lượt sau bỏ luôn tham số.
/// Đừng nâng `anthropic-version` lên `2026-10-21`: bản đó từ chối `temperature` ở mọi model.
extension AnthropicClient {
    /// Kết quả mở luồng SSE: thành công trả `bytes`; lỗi HTTP trả mã + thân lỗi (đã đọc tối đa ~1000 ký tự).
    enum StreamOpening {
        case opened(URLSession.AsyncBytes)
        case failed(status: Int, body: String)
    }

    /// Lỗi "model không nhận `temperature`": HTTP 400 (proxy có thể trả 422) mà thân lỗi nhắc tới tham số này.
    static func isTemperatureRejection(status: Int, body: String) -> Bool {
        guard status == 400 || status == 422 else { return false }
        return body.range(of: "temperature", options: .caseInsensitive) != nil
    }

    /// Trần độ dài thật khi model từ chối `max_tokens` app xin ("max_tokens: 32000 > 8192, which is the maximum…"); không
    /// đọc được số thì lùi về 4096. `nil` = lỗi không phải do `max_tokens`, hoặc đã ở mức thấp nhất.
    static func lowerOutputLimit(requested: Int, status: Int, body: String) -> Int? {
        guard status == 400 || status == 422, requested > 4096, body.contains("max_tokens") else { return nil }
        if let range = body.range(of: #">\s*\d+"#, options: .regularExpression),
           let limit = Int(body[range].drop(while: { !$0.isNumber })), limit > 0, limit < requested {
            return limit
        }
        return 4096
    }

    /// `temperature` của cấu hình, hoặc `nil` (bỏ khỏi JSON) nếu model đã từ chối tham số này trong phiên app.
    func temperatureToSend(for config: AIConfiguration) -> Double? {
        temperatureRejectedModels.contains(config.selectedModel) ? nil : config.temperature
    }

    /// Gửi `/messages` non-streaming; model từ chối `temperature` ⇒ gửi lại ngay bằng cùng key, bỏ tham số này.
    func sendMessages(request: URLRequest, payload: AnthropicMessageRequest) async throws -> (Data, URLResponse) {
        var request = request
        var payload = payload
        while true {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            guard !(200...299).contains(status),
                  payload.temperature != nil,
                  noteTemperatureRejection(model: payload.model, status: status, body: String(decoding: data, as: UTF8.self)) else {
                return (data, response)
            }
            payload = payload.droppingTemperature()
            request.httpBody = try JSONEncoder().encode(payload)
        }
    }

    /// Mở luồng SSE `/messages`, cùng luật gửi lại không kèm `temperature` như `sendMessages`.
    func openMessagesStream(request: URLRequest, payload: AnthropicMessageRequest) async throws -> StreamOpening {
        var request = request
        var payload = payload
        while true {
            let (bytes, response) = try await session.bytes(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            if (200...299).contains(status) { return .opened(bytes) }
            var body = ""
            for try await line in bytes.lines {
                body += line
                if body.count > 1000 { break }
            }
            if payload.temperature != nil,
               noteTemperatureRejection(model: payload.model, status: status, body: body) {
                payload = payload.droppingTemperature()
            } else if let limit = Self.lowerOutputLimit(requested: payload.max_tokens, status: status, body: body) {
                outputLimits[payload.model] = limit
                payload = payload.limitingOutput(to: limit)
            } else {
                return .failed(status: status, body: body)
            }
            request.httpBody = try JSONEncoder().encode(payload)
        }
    }

    /// Lỗi đúng là model từ chối `temperature` ⇒ ghi nhớ model, trả `true` để người gọi gửi lại không kèm tham số.
    private func noteTemperatureRejection(model: String, status: Int, body: String) -> Bool {
        guard Self.isTemperatureRejection(status: status, body: body) else { return false }
        if temperatureRejectedModels.insert(model).inserted {
            AppLogger.shared.log("⚠️ [AI] Anthropic model \(model) không nhận temperature (HTTP \(status)) — gửi lại không kèm tham số này")
        }
        return true
    }
}
