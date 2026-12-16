import Foundation

/// Danh sách chặn của `browser.block(patterns)` ở trình duyệt ẩn (`Engine.newBrowser`, `WebViewLoader`).
///
/// Hợp đồng tiện ích: mẫu là **regex so với cả URL**, mỗi lần gọi `block` **thay** danh sách trước. Trước đợt sửa
/// 2026-12-16 app so chuỗi con và cộng dồn. Giờ một URL bị chặn khi một mẫu:
/// 1. khớp **trọn** URL theo regex — đúng hợp đồng, cùng luật với `waitUrl` của loader này
///    (`WebNetworkCaptureScript.url(_:matchesWaitPattern:allowSubstring:)`): `.*\.js` không chặn `data.json` / `x.jsp`,
///    mẫu khớp được chuỗi rỗng (`ads|`, `x*`) không chặn mọi URL;
/// 2. hoặc xuất hiện nguyên văn trong URL — giữ cho mẫu chuỗi con cũ (`ads.example.com`, `/api?id=`) vẫn chặn như trước.
/// Mẫu không biên dịch được thì chỉ còn luật 2. Phân biệt hoa / thường như trước. Regex biên dịch một lần và nhớ ở
/// cache của `WebNetworkCaptureScript`.
struct BrowserBlockList {
    private let patterns: [String]

    /// Bỏ khoảng trắng hai đầu, bỏ mẫu rỗng và mẫu trùng (như trước).
    init(patterns: [String] = []) {
        var seen = Set<String>()
        var kept: [String] = []
        for raw in patterns {
            let pattern = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !pattern.isEmpty, seen.insert(pattern).inserted else { continue }
            kept.append(pattern)
        }
        self.patterns = kept
    }

    func matches(_ url: String) -> Bool {
        guard !patterns.isEmpty, !url.isEmpty else { return false }
        return patterns.contains { WebNetworkCaptureScript.url(url, matchesWaitPattern: $0, allowSubstring: true) }
    }
}
