import Foundation

/// Link "mở chương" trong chữ của Trợ lý AI (`[Chương 23](tcc-chapter:23)`), số chương đánh từ 1 như người dùng thấy.
public enum AIChapterLink {
    static let scheme = "tcc-chapter"

    public static func markdown(chapterIndex: Int) -> String {
        "[Chương \(chapterIndex + 1)](\(scheme):\(chapterIndex + 1))"
    }

    /// Chỉ số chương (từ 0) của link; `nil` khi là link khác.
    public static func chapterIndex(from url: URL) -> Int? {
        guard url.scheme == scheme, let number = Int(url.absoluteString.dropFirst(scheme.count + 1)), number > 0 else {
            return nil
        }
        return number - 1
    }
}
