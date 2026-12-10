import Foundation
import JavaScriptCore

/// Script `posts` (chủ đề diễn đàn) và `article` (bài báo) — hợp đồng vbook "News & Forum Extensions" (plan
/// `2026-12-10-plan-forum-news-extension.md` đợt D). Script tìm theo khoá `script` của `plugin.json` như mọi script khác;
/// tiện ích loại khác có `posts.js` (LOFTER) cũng chạy được vì item tự gắn `type: "forum"`.
///
/// - `posts`: `execute(url, page)` (`page` = `""` lượt đầu, sau là `data2` lượt trước) ⇒ `{ posts, page, total_pages,
///   headers }` hoặc mảng bài trần. Bài trùng (cùng `id`, thiếu thì `floor`) trong một trang bị bỏ; `id` thiếu cả hai ⇒
///   `#<vị trí>`. Token trang kế rỗng / trùng token vào ⇒ hết.
/// - `article`: `execute(url)` ⇒ một object bài báo.
extension ExtensionManager {
    func forumPosts(localPath: String, downloadUrl: String = "", configJson: String = "{}", url: String,
                    page: String) async throws -> ForumPostsPage {
        let value = try await runForumNewsScript(localPath: localPath, downloadUrl: downloadUrl, configJson: configJson,
                                                 scriptKey: "posts", arguments: [url, page])
        let sourceHost = ExtensionHostResolver.sourceUrl(localPath: localPath)
        var result = withExtendedLifetime(value.runner) { Self.postsPage(value.data, sourceHost: sourceHost) }
        result.next = value.next.flatMap { $0 == page ? nil : $0 }
        updateDiagnostics(action: "posts", input: "url: \(url), page: \(page)", status: "Success",
                          details: "Parsed \(result.posts.count) posts")
        return result
    }

    func newsArticle(localPath: String, downloadUrl: String = "", configJson: String = "{}", url: String) async throws -> NewsArticle {
        let value = try await runForumNewsScript(localPath: localPath, downloadUrl: downloadUrl, configJson: configJson,
                                                 scriptKey: "article", arguments: [url])
        let sourceHost = ExtensionHostResolver.sourceUrl(localPath: localPath)
        let article = withExtendedLifetime(value.runner) { Self.article(value.data, sourceHost: sourceHost) }
        updateDiagnostics(action: "article", input: "url: \(url)", status: "Success",
                          details: "Parsed \(article.content.count) chars")
        return article
    }

    /// Chạy script theo khoá `scriptKey` rồi trả `data` + token trang kế. Lỗi bọc `ExtensionLoadError` (nút "Mở link lỗi").
    private func runForumNewsScript(localPath: String, downloadUrl: String, configJson: String, scriptKey: String,
                                    arguments: [Any]) async throws -> (data: JSValue, next: String?, runner: JSExecutor) {
        var executor: JSExecutor?
        do {
            let script = try entryScript(localPath: localPath, scriptKey: scriptKey)
            AppLogger.shared.log("🔍 [ExtensionManager][\(script.fileName)]: arguments=\(arguments)")
            let runner = JSExecutor(localPath: localPath, downloadUrl: downloadUrl)
            executor = runner
            runner.injectGlobals(getCombinedConfigs(localPath: localPath, configJson: configJson))
            let raw = try await runner.runAsync(scriptContent: try script.text(), functionName: "execute", arguments: arguments)
            let own = raw.isObject ? JSValueReader.opaqueString(raw.objectForKeyedSubscript("next")) : nil
            let next = own.flatMap { token -> String? in
                let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
                return trimmed.isEmpty || JSValueReader.isNullLiteral(trimmed) ? nil : token
            }
            let data = try verifyJSResponse(raw, extName: ExtensionPackageReader.packageName(localPath: localPath),
                                            scriptName: scriptKey)
            return (data, next, runner)
        } catch {
            if !(error is CancellationError) {
                AppLogger.shared.log("❌ [ExtensionManager] \(scriptKey) lỗi: \(error.localizedDescription)")
            }
            updateDiagnostics(action: scriptKey, input: "arguments: \(arguments)", status: "Error", details: error.localizedDescription)
            throw ExtensionLoadError.wrapping(error, executor: executor)
        }
    }

    // MARK: - posts

    private static func postsPage(_ data: JSValue, sourceHost: String?) -> ForumPostsPage {
        let isWrapped = JSValueReader.isPlainObject(data)
        let rawPosts = isWrapped ? JSValueReader.array(data.forProperty("posts")) : JSValueReader.array(data)
        let pageHeaders = isWrapped ? JSValueReader.stringDictionary(data.forProperty("headers")) : [:]
        var posts: [ForumPost] = []
        var seen: Set<String> = []
        for (index, raw) in rawPosts.enumerated() where JSValueReader.isPlainObject(raw) {
            var post = forumPost(raw, sourceHost: sourceHost, pageHeaders: pageHeaders)
            if post.id.isEmpty { post.id = post.floor.isEmpty ? "#\(index)" : "floor:\(post.floor)" }
            guard seen.insert(post.id).inserted else { continue }
            posts.append(post)
        }
        let totalPages = isWrapped ? JSValueReader.int(data.forProperty("total_pages")).flatMap { $0 > 0 ? $0 : nil } : nil
        let page = isWrapped ? JSValueReader.int(data.forProperty("page")) : nil
        return ForumPostsPage(posts: posts, page: page, totalPages: totalPages, next: nil, headers: pageHeaders)
    }

    private static func forumPost(_ raw: JSValue, sourceHost: String?, pageHeaders: [String: String]) -> ForumPost {
        let rawUser: JSValue? = raw.forProperty("user")
        let userIsObject = JSValueReader.isPlainObject(rawUser)
        // `user` là object (hợp đồng) hoặc chuỗi tên trần (script lười).
        var user = ForumPost.User(name: text(userIsObject ? rawUser?.forProperty("name") : rawUser))
        if userIsObject, let rawUser {
            user.id = text(rawUser.forProperty("id"))
            user.avatar = asset(text(rawUser.forProperty("avatar")), sourceHost: sourceHost)
            user.link = text(rawUser.forProperty("link"))
            user.title = text(rawUser.forProperty("title"))
            user.role = text(rawUser.forProperty("role"))
            user.badges = JSValueReader.stringArray(rawUser.forProperty("badges"))
            user.joined = ForumNewsTimeFormatter.display(text(rawUser.forProperty("joined")))
            user.postsCount = JSValueReader.int(rawUser.forProperty("posts_count"))
            user.reputation = text(rawUser.forProperty("reputation"))
            user.online = flag(rawUser.forProperty("online"))
        }
        if user.name.isEmpty { user.name = "Ẩn danh" }

        var post = ForumPost(id: text(raw.forProperty("id")), user: user)
        post.floor = text(raw.forProperty("floor"))
        post.url = text(raw.forProperty("url"))
        post.isOP = flag(raw.forProperty("is_op"))
        post.time = ForumNewsTimeFormatter.display(text(raw.forProperty("time")))
        post.content = JSValueReader.cleanString(raw.forProperty("content")) ?? ""
        post.contentIsMarkdown = text(raw.forProperty("content_format")).lowercased() == "markdown"
        post.signature = JSValueReader.cleanString(raw.forProperty("signature")) ?? ""
        post.signatureIsMarkdown = text(raw.forProperty("signature_format")).lowercased() == "markdown"
        post.edited = editedLabel(raw.forProperty("edited"))
        post.likes = JSValueReader.int(raw.forProperty("likes")) ?? 0
        post.dislikes = JSValueReader.int(raw.forProperty("dislikes")) ?? 0
        post.reactions = JSValueReader.array(raw.forProperty("reactions")).compactMap { reaction -> ForumPost.Reaction? in
            guard JSValueReader.isPlainObject(reaction) else { return nil }
            let type = text(reaction.forProperty("type"))
            let icon = asset(text(reaction.forProperty("icon")), sourceHost: sourceHost)
            guard !type.isEmpty || !icon.isEmpty else { return nil }
            return ForumPost.Reaction(type: type, count: JSValueReader.int(reaction.forProperty("count")) ?? 0, icon: icon,
                                      users: JSValueReader.stringArray(reaction.forProperty("users")))
        }
        if let replyTo = raw.forProperty("reply_to"), JSValueReader.isPlainObject(replyTo) {
            post.replyToFloor = text(replyTo.forProperty("floor"))
            post.replyToUser = text(replyTo.forProperty("user"))
        }
        post.attachments = JSValueReader.array(raw.forProperty("attachments")).compactMap { item -> ForumPost.Attachment? in
            guard JSValueReader.isPlainObject(item) else { return nil }
            let link = text(item.forProperty("link"))
            guard !link.isEmpty else { return nil }
            let name = text(item.forProperty("name"))
            return ForumPost.Attachment(type: text(item.forProperty("type")), link: link,
                                        name: name.isEmpty ? (URL(string: link)?.lastPathComponent ?? link) : name,
                                        size: text(item.forProperty("size")))
        }
        post.headers = pageHeaders.merging(JSValueReader.stringDictionary(raw.forProperty("headers"))) { _, own in own }
        return post
    }

    /// `edited`: chuỗi, hoặc `{ time, by, reason }` ⇒ "sửa <giờ> bởi <ai> · <lý do>"; `true` ⇒ "đã sửa".
    private static func editedLabel(_ value: JSValue?) -> String {
        guard let value, JSValueReader.isPresent(value) else { return "" }
        if value.isBoolean { return value.toBool() ? "đã sửa" : "" }
        guard JSValueReader.isPlainObject(value) else {
            let raw = text(value)
            return raw.isEmpty ? "" : "sửa \(ForumNewsTimeFormatter.display(raw))"
        }
        var parts = ["sửa"]
        let time = text(value.forProperty("time"))
        if !time.isEmpty { parts.append(ForumNewsTimeFormatter.display(time)) }
        let by = text(value.forProperty("by"))
        if !by.isEmpty { parts.append("bởi \(by)") }
        var label = parts.joined(separator: " ")
        let reason = text(value.forProperty("reason"))
        if !reason.isEmpty { label += " · \(reason)" }
        return label
    }

    // MARK: - article

    private static func article(_ data: JSValue, sourceHost: String?) -> NewsArticle {
        let comments = JSValueReader.array(data.forProperty("comments")).compactMap { raw -> NewsArticle.Comment? in
            guard JSValueReader.isPlainObject(raw) else { return nil }
            let script = text(raw.forProperty("script"))
            guard !script.isEmpty else { return nil }
            let title = text(raw.forProperty("title"))
            return NewsArticle.Comment(title: title.isEmpty ? "Bình luận" : title,
                                       input: JSValueReader.cleanString(raw.forProperty("input")) ?? "", script: script)
        }
        return NewsArticle(
            name: ThreadTitleTagParser.plainTitle(text(data.forProperty("name"))),
            author: text(data.forProperty("author")),
            cover: asset(text(data.forProperty("cover")), sourceHost: sourceHost),
            time: ForumNewsTimeFormatter.display(text(data.forProperty("time"))),
            editedTime: ForumNewsTimeFormatter.display(text(data.forProperty("edited_time"))),
            sourceName: text(data.forProperty("source_name")),
            tags: JSValueReader.stringArray(data.forProperty("tags")),
            content: JSValueReader.cleanString(data.forProperty("content")) ?? "",
            contentIsMarkdown: text(data.forProperty("content_format")).lowercased() == "markdown",
            headers: JSValueReader.stringDictionary(data.forProperty("headers")),
            comments: comments
        )
    }

    // MARK: - Đọc trường

    private static func text(_ value: JSValue?) -> String {
        (JSValueReader.cleanString(value) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func flag(_ value: JSValue?) -> Bool {
        guard let value, JSValueReader.isPresent(value) else { return false }
        if value.isBoolean { return value.toBool() }
        return ["true", "1"].contains((JSValueReader.string(value) ?? "").lowercased())
    }

    private static func asset(_ raw: String, sourceHost: String?) -> String {
        raw.isEmpty ? "" : ExtensionURLFormatter.resolveAssetURL(raw, host: sourceHost)
    }
}
