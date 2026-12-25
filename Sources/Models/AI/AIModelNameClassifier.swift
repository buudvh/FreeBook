import Foundation

/// Đoán model có dùng để chat được không, theo tên — API `/models` trả lẫn cả model tạo ảnh, giọng nói, embedding.
/// Chỉ dùng để xếp nhóm trong bảng "Chọn model muốn thêm": đoán sai thì model vẫn chọn được ở nhóm dưới.
public enum AIModelNameClassifier {
    private static let nonChatMarkers = [
        "embed", "tts", "whisper", "transcribe", "audio", "speech", "realtime", "-live", "image", "imagen", "dall-e",
        "veo", "sora", "video", "lyria", "moderation", "rerank", "guard", "aqa"
    ]

    public static func isLikelyChat(_ model: String) -> Bool {
        let name = model.lowercased()
        return !nonChatMarkers.contains { name.contains($0) }
    }
}
