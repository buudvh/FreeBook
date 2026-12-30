import Foundation
import JavaScriptCore

/// Đọc an toàn kết quả script (`search`, script tuỳ chọn, `detail`, `toc`, `genre`, `home`) theo hợp đồng
/// extension (extension-api.md).
///
/// - Mọi trường đọc qua `JSValueReader.cleanString`: `undefined`/`null`/`"null"`/`"undefined"` là **thiếu** —
///   `JSValue.toString()` từng biến chúng thành chữ "undefined" hiện lên giao diện.
/// - Chỉ resolve **bìa** (`resolveAssetURL`, host: host item → tham số host → `source`). `link`/`url` giữ nguyên
///   văn vì là khoá nhận diện sách/chương (đã lưu trên kệ, lịch sử, ChapterStore).
/// - `source` tra **một lần mỗi lượt gọi script** (`ExtensionHostResolver.sourceUrl(localPath:)`), không theo dòng.
extension ExtensionManager {
    /// Host dùng để resolve URL **tham số** của script (`detail`/`toc`/`page`/`chap`): host truyền vào (khác rỗng),
    /// không có thì `source` của tiện ích.
    internal static func scriptHost(_ host: String?, localPath: String) -> String? {
        ExtensionHostResolver.nonEmpty(host) ?? ExtensionHostResolver.sourceUrl(localPath: localPath)
    }

    /// Host ghép bìa: host của item → host dự phòng (tham số `host` của `detail`) → `source`.
    internal static func coverHost(itemHost: String?, fallbackHost: String? = nil, sourceHost: String?) -> String? {
        ExtensionHostResolver.nonEmpty(itemHost)
            ?? ExtensionHostResolver.nonEmpty(fallbackHost)
            ?? ExtensionHostResolver.nonEmpty(sourceHost)
    }

    /// Giá trị chuỗi đầu tiên **có mặt** theo thứ tự khoá (giá trị `""` vẫn tính là có mặt).
    internal static func firstString(_ dict: [String: JSValue], _ keys: [String]) -> String? {
        for key in keys {
            if let value = JSValueReader.cleanString(dict[key]) { return value }
        }
        return nil
    }

    /// Như `firstString` cho dictionary Foundation (`parseJSObject` của `detail`).
    internal static func foundationString(_ dict: [String: Any], _ keys: [String]) -> String? {
        for key in keys {
            if let value = JSValueReader.cleanString(any: dict[key]) { return value }
        }
        return nil
    }

    /// Một item danh sách. `nameKeys`: script tuỳ chọn (bình luận…) còn nhận `username`/`author` làm tên.
    /// Trường của bình luận (`avatar`, `replies`, `reply_source`, `reply_count`) đọc cho mọi item — thiếu thì rỗng.
    /// `replyDepth > 0` = đang đọc một trả lời: không đọc `replies`/`reply_source` của nó (`commentReplies` lo).
    internal static func listItem(
        from dict: [String: JSValue],
        nameKeys: [String] = ["name"],
        sourceHost: String?,
        replyDepth: Int = 0
    ) -> ExtensionItemResult {
        let host = JSValueReader.cleanString(dict["host"]) ?? ""
        let cover = firstString(dict, ["cover"]) ?? ""
        let assetHost = coverHost(itemHost: host, sourceHost: sourceHost)
        let isTopLevel = replyDepth == 0
        var item = ExtensionItemResult(
            name: firstString(dict, nameKeys) ?? "",
            author: firstString(dict, ["author"]) ?? "",
            description: firstString(dict, ["description", "desc"]) ?? "",
            content: firstString(dict, ["content"]) ?? "",
            cover: ExtensionURLFormatter.resolveAssetURL(cover, host: assetHost),
            link: firstString(dict, ["link", "url"]) ?? "",
            host: host,
            tag: (firstString(dict, ["tag"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            type: (firstString(dict, ["type"]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            avatar: ExtensionURLFormatter.resolveAssetURL(firstString(dict, ["avatar"]) ?? "", host: assetHost),
            replies: isTopLevel ? commentReplies(dict["replies"], nameKeys: nameKeys, sourceHost: sourceHost, depth: 1) : [],
            replySource: isTopLevel ? commentReplySource(dict["reply_source"]) : nil,
            replyCount: JSValueReader.int(dict["reply_count"]).flatMap { $0 > 0 ? $0 : nil }
        )
        if isTopLevel {
            let info = forumListInfo(dict)
            item.forumInfo = info.isEmpty ? nil : info
        }
        return item
    }

    /// Trường diễn đàn / tin tức của item (hợp đồng vbook). `replies` là **chữ / số** ở đây — mảng `replies` của bình luận
    /// (đọc ở `commentReplies`) không phải chữ nên bị bỏ qua.
    internal static func forumListInfo(_ dict: [String: JSValue]) -> ForumListInfo {
        func text(_ key: String) -> String {
            (JSValueReader.cleanString(dict[key]) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func flag(_ key: String) -> Bool {
            guard let value = dict[key], JSValueReader.isPresent(value) else { return false }
            if value.isBoolean { return value.toBool() }
            return ["true", "1"].contains((JSValueReader.string(value) ?? "").lowercased())
        }
        var info = ForumListInfo()
        info.time = text("time")
        info.replies = text("replies")
        info.views = text("views")
        info.board = text("board")
        if let last = dict["last_post"], JSValueReader.isPlainObject(last) {
            info.lastPostUser = (JSValueReader.cleanString(last.forProperty("user")) ?? "").trimmingCharacters(in: .whitespaces)
            info.lastPostTime = (JSValueReader.cleanString(last.forProperty("time")) ?? "").trimmingCharacters(in: .whitespaces)
        }
        info.isPinned = flag("pinned")
        info.isLocked = flag("locked")
        info.isHot = flag("hot")
        info.threadCount = text("threads")
        info.postCount = text("posts")
        return info
    }

    /// Trần độ sâu khi đọc `replies` lồng nhau — script lỗi trả vòng lặp object không làm treo parse.
    private static let maxReplyDepth = 8

    /// `replies` của bình luận (hợp đồng: mảng cùng dạng bình luận, lồng tuỳ ý). App hiện **một** cấp ⇒ trả lời của
    /// trả lời đứng ngay sau trả lời cha. Trả lời không có cả nội dung lẫn mô tả bị bỏ (cùng luật với bình luận).
    internal static func commentReplies(_ value: JSValue?, nameKeys: [String], sourceHost: String?, depth: Int) -> [ExtensionItemResult] {
        guard depth <= maxReplyDepth else { return [] }
        var result: [ExtensionItemResult] = []
        for element in JSValueReader.array(value) where JSValueReader.isPlainObject(element) {
            var dict: [String: JSValue] = [:]
            for key in JSValueReader.keys(element) {
                dict[key] = element.forProperty(key)
            }
            let reply = listItem(from: dict, nameKeys: nameKeys, sourceHost: sourceHost, replyDepth: depth)
            if !reply.content.isEmpty || !reply.description.isEmpty {
                result.append(reply)
            }
            result.append(contentsOf: commentReplies(dict["replies"], nameKeys: nameKeys, sourceHost: sourceHost, depth: depth + 1))
        }
        return result
    }

    /// `reply_source: {input, script}` — thiếu `input` ⇒ không có nguồn; thiếu `script` ⇒ `comment.js`.
    private static func commentReplySource(_ value: JSValue?) -> CommentReplySource? {
        guard let value, JSValueReader.isPlainObject(value),
              let input = JSValueReader.cleanString(value.forProperty("input")), !input.isEmpty else { return nil }
        let script = ExtensionHostResolver.nonEmpty(JSValueReader.cleanString(value.forProperty("script"))) ?? "comment.js"
        return CommentReplySource(input: input, script: script)
    }

    /// Một dòng mục lục. Thiếu khoá `host` (hoặc `undefined`/`null`) ⇒ `source`; `host: ""` ⇒ giữ `""`.
    /// `flagsSections` (truyện tranh/video): dòng `type: "section"` được giữ và gắn `isSection`; truyện chữ giữ
    /// dòng đó như chương thường (hành vi cũ, chỉ số chương đã lưu không lệch).
    /// `readsAccess` (truyện chữ/tranh — loại có mục lục vẽ icon khoá): đọc cờ `lock` / `pay` và bỏ ký hiệu khoá ở cuối tên.
    internal static func chapterItem(
        from dict: [String: JSValue], sourceHost: String?, flagsSections: Bool, readsAccess: Bool
    ) -> ChapterResult {
        let isSection = flagsSections && JSValueReader.cleanString(dict["type"])?.lowercased() == "section"
        let access: ChapterAccess = readsAccess && !isSection
            ? .resolve(lock: optionalFlag(dict["lock"]), pay: optionalFlag(dict["pay"]))
            : .free
        return ChapterResult(
            name: access.strippingMark(firstString(dict, ["name"]) ?? ""),
            url: firstString(dict, ["url", "link"]) ?? "",
            host: JSValueReader.cleanString(dict["host"]) ?? (sourceHost ?? ""),
            isSection: isSection,
            itemDescription: JSValueReader.cleanString(dict["description"])?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            access: access
        )
    }

    /// Cờ đúng / sai của script; `nil` = thiếu khoá (`undefined` / `null`), khác với `false`.
    private static func optionalFlag(_ value: JSValue?) -> Bool? {
        guard let value, JSValueReader.isPresent(value) else { return nil }
        if value.isBoolean { return value.toBool() }
        return ["true", "1"].contains((JSValueReader.string(value) ?? "").lowercased())
    }

    /// Tab `home` / thể loại `genre`: `{title, input, script}`, dạng cũ `{name, link}`. Khoá `input` có mặt mà
    /// `null` ⇒ `""` (script của tab thường bỏ qua input); thiếu tên hoặc thiếu cả `input` lẫn `link` ⇒ bỏ.
    internal static func categoryItems(from jsArray: [[String: JSValue]]) -> [CategoryResult] {
        jsArray.compactMap { dict -> CategoryResult? in
            guard let title = firstString(dict, ["title", "name"]) else { return nil }
            let input: String? = dict["input"] != nil
                ? (JSValueReader.cleanString(dict["input"]) ?? "")
                : firstString(dict, ["link"])
            guard let input else { return nil }
            let script = ExtensionHostResolver.nonEmpty(firstString(dict, ["script"])) ?? "search.js"
            let type = ExtensionHostResolver.nonEmpty(firstString(dict, ["type"]))
            return CategoryResult(title: title, input: input, script: script, type: type)
        }
    }

    /// `genres`/`suggests`/`comments` của `detail` (mảng `{title, input, script}`); thiếu `input` ⇒ bỏ, thiếu `title`
    /// ⇒ `fallbackTitle` (không có ⇒ bỏ).
    internal static func detailCategories(_ value: Any?, defaultScript: String, fallbackTitle: String? = nil) -> [CategoryResult] {
        guard let items = value as? [[String: Any]] else { return [] }
        return items.compactMap { item -> CategoryResult? in
            let title = foundationString(item, ["title"]).flatMap { $0.isEmpty ? nil : $0 } ?? fallbackTitle
            guard let title,
                  let input = foundationString(item, ["input"]), !input.isEmpty else { return nil }
            let script = ExtensionHostResolver.nonEmpty(foundationString(item, ["script"])) ?? defaultScript
            return CategoryResult(title: title, input: input, script: script)
        }
    }

    /// Nguồn bình luận của `detail`: `comment` (một object, hiện trước) rồi `comments` (mảng) — theo hợp đồng.
    /// Tiện ích hay bỏ `title` của nguồn bình luận ⇒ mặc định "Bình luận"; trùng nguồn (cùng title + input) ⇒ giữ một.
    internal static func detailCommentSources(_ dict: [String: Any]) -> [CategoryResult] {
        // `comment` lỡ trả mảng thì đọc như `comments`.
        var single: Any? = dict["comment"]
        if let object = single as? [String: Any] { single = [object] }
        let sources = detailCategories(single, defaultScript: "comment.js", fallbackTitle: "Bình luận")
            + detailCategories(dict["comments"], defaultScript: "comment.js", fallbackTitle: "Bình luận")
        var seen = Set<String>()
        return sources.filter { seen.insert($0.id).inserted }
    }
}
