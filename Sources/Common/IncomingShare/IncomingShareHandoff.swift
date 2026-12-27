import Foundation

/// Chuyển link / file từ tiện ích chia sẻ (`Sources/ShareExtension`) sang app. File này biên dịch vào **cả hai** target nên
/// chỉ dùng Foundation.
///
/// Mỗi lượt chia sẻ là một thư mục `<App Group>/IncomingShare/<id>/` có `payload.json` (ghi sau cùng) và file kèm theo nếu
/// có. App đọc khi được mở bằng `tangcongcac://share?id=…&url=…`, hoặc lần active kế tiếp khi iOS không cho tiện ích mở app.
///
/// Tên App Group do công cụ ký đặt nên phải đọc từ hồ sơ ký lúc chạy. Không có hồ sơ / nhóm (LiveContainer, máy ảo, ký bằng
/// chứng chỉ không có nhóm) ⇒ mọi hàm trả rỗng, link vẫn đi được bằng tham số `url`.
enum IncomingShareHandoff {
    struct Payload: Codable {
        let id: UUID
        let link: String?
        let fileName: String?
        let date: Date
    }

    /// Một lượt đang chờ trong App Group.
    struct Pending {
        let payload: Payload
        let directory: URL

        var fileURL: URL? {
            payload.fileName.map { directory.appendingPathComponent($0, isDirectory: false) }
        }
    }

    static let scheme = "tangcongcac"
    private static let folderName = "IncomingShare"
    private static let payloadName = "payload.json"
    /// Lượt cũ hơn mốc này thì bỏ: mở app ngày hôm sau mà bật link cũ lên là khó hiểu.
    private static let maxAge: TimeInterval = 24 * 60 * 60

    // MARK: - Link mở app

    static func openURL(id: UUID, link: String?) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "share"
        var items = [URLQueryItem(name: "id", value: id.uuidString)]
        if let link { items.append(URLQueryItem(name: "url", value: link)) }
        components.queryItems = items
        return components.url
    }

    /// `nil` = không phải link của app.
    static func parse(_ url: URL) -> (id: UUID?, link: String?)? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let id = items.first { $0.name == "id" }?.value.flatMap { UUID(uuidString: $0) }
        let link = items.first { $0.name == "url" }?.value.flatMap { webLink(in: $0) }
        return (id, link)
    }

    /// Link http(s) đầu tiên trong chữ được chia sẻ (nhiều app gửi "tên truyện + link").
    static func webLink(in text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // `URL(string:)` từ iOS 17 tự mã hoá khoảng trắng ⇒ "link + tên truyện" cũng thành URL, phải loại trước.
        if trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
           let url = URL(string: trimmed), isWebURL(url) { return trimmed }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        return detector.matches(in: trimmed, options: [], range: range)
            .compactMap(\.url)
            .first(where: isWebURL)?
            .absoluteString
    }

    static func isWebURL(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return (scheme == "http" || scheme == "https") && !(url.host ?? "").isEmpty
    }

    // MARK: - App Group

    /// Ghi một lượt chia sẻ. `false` = không có App Group hoặc ghi lỗi.
    static func save(id: UUID, link: String?, file: URL?) -> Bool {
        guard let root = rootURL() else { return false }
        let directory = root.appendingPathComponent(id.uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            var fileName: String?
            if let file {
                let name = file.lastPathComponent
                guard !name.isEmpty, name != payloadName, name != "/", name != ".." else { return false }
                try FileManager.default.copyItem(at: file, to: directory.appendingPathComponent(name, isDirectory: false))
                fileName = name
            }
            let payload = Payload(id: id, link: link, fileName: fileName, date: Date())
            try JSONEncoder().encode(payload)
                .write(to: directory.appendingPathComponent(payloadName), options: .atomic)
            return true
        } catch {
            try? FileManager.default.removeItem(at: directory)
            return false
        }
    }

    /// Các lượt đang chờ, cũ trước mới sau. Lượt hỏng / quá hạn bị xoá luôn.
    static func pending() -> [Pending] {
        guard let root = rootURL(),
              let children = try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: [.contentModificationDateKey]
              ) else { return [] }
        var result: [Pending] = []
        for directory in children {
            guard let id = UUID(uuidString: directory.lastPathComponent) else { continue }
            guard let data = try? Data(contentsOf: directory.appendingPathComponent(payloadName)),
                  let payload = try? JSONDecoder().decode(Payload.self, from: data), payload.id == id else {
                // Chưa có `payload.json`: tiện ích có thể còn đang chép file ⇒ chỉ xoá khi đã cũ.
                let modified = (try? directory.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                if let modified, Date().timeIntervalSince(modified) > maxAge { discard(directory) }
                continue
            }
            let hasSafeName = payload.fileName.map { !$0.contains("/") && $0 != ".." } ?? true
            guard hasSafeName, Date().timeIntervalSince(payload.date) < maxAge else {
                discard(directory)
                continue
            }
            result.append(Pending(payload: payload, directory: directory))
        }
        return result.sorted { $0.payload.date < $1.payload.date }
    }

    static func discard(_ directory: URL) {
        guard UUID(uuidString: directory.lastPathComponent) != nil,
              directory.deletingLastPathComponent().lastPathComponent == folderName else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    private static func rootURL() -> URL? {
        guard let group = signedAppGroup,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) else { return nil }
        return container.appendingPathComponent(folderName, isDirectory: true)
    }

    /// App và tiện ích ký cùng hồ sơ ⇒ cùng danh sách nhóm; chọn theo cùng một luật để hai bên ra cùng một nhóm.
    private static let signedAppGroup: String? = {
        guard let data = signingProfileData(),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: data.subdata(in: start.lowerBound..<end.upperBound), options: [], format: nil
              ) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else { return nil }
        let sorted = groups.sorted()
        return sorted.first { $0.lowercased().contains("freebook") } ?? sorted.first
    }()

    /// Có công cụ ký chỉ đặt hồ sơ trong app, không đặt trong tiện ích ⇒ tiện ích đọc hồ sơ của app chứa nó
    /// (`X.app/PlugIns/Y.appex`).
    private static func signingProfileData() -> Data? {
        let profileName = "embedded.mobileprovision"
        let bundle = Bundle.main.bundleURL
        if let data = try? Data(contentsOf: bundle.appendingPathComponent(profileName)) { return data }
        guard bundle.pathExtension == "appex" else { return nil }
        let app = bundle.deletingLastPathComponent().deletingLastPathComponent()
        return try? Data(contentsOf: app.appendingPathComponent(profileName))
    }
}
