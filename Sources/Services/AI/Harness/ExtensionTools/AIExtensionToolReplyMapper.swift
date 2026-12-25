import Foundation
import JavaScriptCore

/// `data` của `Response.success(...)` ⇒ `AIExtensionToolReply`. Khoan dung: trường sai kiểu thì bỏ, chuỗi trần là `text`.
enum AIExtensionToolReplyMapper {
    private static let maxLinks = 10
    private static let maxPictures = 12
    /// Một trang danh sách có thể dẫn hàng chục truyện; app chỉ giữ link tiện ích đã cài mở được.
    private static let maxBooks = 60
    private static let maxProposals = 20
    private static let maxColumns = 8
    private static let maxRows = 50
    /// Trần giữ trong RAM; mỗi lần đưa cho AI chỉ một phần (`AIBookToolbox+ExtensionTools`).
    private static let maxText = 60_000

    static func reply(from value: JSValue) -> AIExtensionToolReply {
        var reply = AIExtensionToolReply()
        guard JSValueReader.isPlainObject(value) else {
            reply.text = String((JSValueReader.opaqueString(value) ?? "").prefix(maxText))
            return reply
        }
        reply.text = String(text(value, "text").prefix(maxText))
        reply.note = String(text(value, "note").prefix(40))
        reply.output.links = objects(value, "results").compactMap(link).prefix(maxLinks).map { $0 }
        reply.output.pictures = objects(value, "images").compactMap(picture).prefix(maxPictures).map { $0 }
        reply.output.table = table(value.forProperty("table"))
        reply.output.verification = verification(value.forProperty("verify"))
        reply.books = objects(value, "books").compactMap(book).prefix(maxBooks).map { $0 }
        reply.proposals = objects(value, "proposals").prefix(maxProposals)
            .compactMap(JSValueReader.jsonString).compactMap(AIJSONValue.parse)
        return reply
    }

    /// Chỉ nhận link http(s) tuyệt đối.
    static func webURL(_ text: String) -> String? {
        guard let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host?.isEmpty == false else { return nil }
        return text
    }

    private static func link(_ value: JSValue) -> AIExtensionToolOutput.Link? {
        guard let url = webURL(text(value, "url")) else { return nil }
        let title = text(value, "title")
        return AIExtensionToolOutput.Link(
            title: String((title.isEmpty ? url : title).prefix(160)), url: url,
            summary: String(text(value, "summary").prefix(300))
        )
    }

    private static func picture(_ value: JSValue) -> AIExtensionToolOutput.Picture? {
        guard let url = webURL(text(value, "url")) else { return nil }
        return AIExtensionToolOutput.Picture(
            title: String(text(value, "title").prefix(120)), url: url, page: webURL(text(value, "page")) ?? ""
        )
    }

    private static func book(_ value: JSValue) -> AIExtensionToolReply.Book? {
        let title = text(value, "title")
        guard !title.isEmpty, let link = webURL(text(value, "link")) else { return nil }
        return AIExtensionToolReply.Book(
            title: String(title.prefix(160)), author: String(text(value, "author").prefix(80)),
            cover: webURL(text(value, "cover")) ?? "", link: link
        )
    }

    private static func table(_ value: JSValue?) -> AIExtensionToolOutput.Table? {
        guard let value, JSValueReader.isPlainObject(value) else { return nil }
        let columns = cells(value.forProperty("columns"))
        let rows = JSValueReader.array(value.forProperty("rows")).prefix(maxRows).map(cells).filter { !$0.isEmpty }
        guard !columns.isEmpty, !rows.isEmpty else { return nil }
        // Hàng thiếu ô thì bù rỗng để bảng không lệch cột.
        return AIExtensionToolOutput.Table(columns: columns, rows: rows.map { row in
            (0..<columns.count).map { row.indices.contains($0) ? row[$0] : "" }
        })
    }

    private static func cells(_ value: JSValue?) -> [String] {
        JSValueReader.array(value).prefix(maxColumns).map { String((JSValueReader.cleanString($0) ?? "").prefix(200)) }
    }

    private static func verification(_ value: JSValue?) -> AIExtensionToolOutput.Verification? {
        guard let value, JSValueReader.isPlainObject(value), let url = webURL(text(value, "url")) else { return nil }
        let host = URL(string: url)?.host ?? "Trang web"
        let title = text(value, "title")
        let button = text(value, "button")
        return AIExtensionToolOutput.Verification(
            title: title.isEmpty ? "\(host) đang đòi xác minh" : String(title.prefix(80)),
            text: String(text(value, "text").prefix(300)),
            button: button.isEmpty ? "Mở trang" : String(button.prefix(24)),
            url: url
        )
    }

    private static func objects(_ value: JSValue, _ key: String) -> [JSValue] {
        JSValueReader.array(value.forProperty(key)).filter { JSValueReader.isPlainObject($0) }
    }

    private static func text(_ value: JSValue, _ key: String) -> String {
        (JSValueReader.cleanString(value.forProperty(key)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
