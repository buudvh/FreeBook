import Foundation

/// Kết quả tải sẵn một giọng của `NghiTTSClient.prefetchModels` (tách khỏi `NghiTTSClient.swift` ở 1.3.1256 — mỗi file một
/// kiểu chính).
public struct PrefetchResult: Codable {
    public let voice: String
    public let onnxCached: Bool
    public let configCached: Bool
    public let bytes: Int64
    public let message: String
}
