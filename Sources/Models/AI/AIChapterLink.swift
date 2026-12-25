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

    /// Các chương (chỉ số từ 0) được nhắc trong câu trả lời, theo thứ tự, không trùng.
    public static func chapterIndices(in content: String) -> [Int] {
        var indices: [Int] = []
        for piece in content.components(separatedBy: "](\(scheme):").dropFirst() {
            guard let number = Int(piece.prefix { $0.isASCII && $0.isNumber }), number > 0, !indices.contains(number - 1) else {
                continue
            }
            indices.append(number - 1)
        }
        return indices
    }
}
