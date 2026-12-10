import Foundation

/// Nhận nội dung nhúng của site quen trong bài báo / bài diễn đàn (hợp đồng vbook "Embeds"): `<iframe>` (`src`, `data-src`,
/// `data-s9e-mediaembed-src`, cả khung `s9e.github.io/iframe/2/<site>.min.html#<id>`) của YouTube (cả Shorts, `start` /
/// `t`), Vimeo, Dailymotion, Streamable, TikTok, X / Twitter, Instagram, Facebook, Reddit, Threads, Spotify, SoundCloud;
/// blockquote `twitter-tweet` / `instagram-media` / `tiktok-embed` / `reddit-embed-bq` / `text-post-media`; `div.fb-post` /
/// `fb-video` (`data-href`). Iframe khác ⇒ `nil` (bỏ). Thuần.
enum RichEmbedDetector {
    private static let sites: [(host: String, name: String)] = [
        ("youtube.com", "YouTube"), ("youtube-nocookie.com", "YouTube"), ("youtu.be", "YouTube"),
        ("vimeo.com", "Vimeo"), ("dailymotion.com", "Dailymotion"), ("dai.ly", "Dailymotion"),
        ("streamable.com", "Streamable"), ("tiktok.com", "TikTok"), ("twitter.com", "X"), ("x.com", "X"),
        ("instagram.com", "Instagram"), ("facebook.com", "Facebook"), ("reddit.com", "Reddit"),
        ("threads.net", "Threads"), ("threads.com", "Threads"), ("spotify.com", "Spotify"), ("soundcloud.com", "SoundCloud")
    ]

    /// Iframe ⇒ embed (site quen) hoặc `nil`.
    static func iframe(src rawSrc: String) -> RichBlock.Embed? {
        var src = rawSrc.trimmingCharacters(in: .whitespacesAndNewlines)
        if src.hasPrefix("//") { src = "https:" + src }
        guard let url = URL(string: src), let host = url.host?.lowercased() else { return nil }
        if host == "s9e.github.io", url.path.contains("/iframe/2/") {
            return s9eEmbed(url)
        }
        if let id = youTubeId(url) { return youTube(id: id, start: youTubeStart(url)) }
        guard let site = siteName(host) else { return nil }
        return RichBlock.Embed(site: site, pageURL: src, playerURL: src, thumbnail: nil)
    }

    /// Link trang (blockquote / `div.fb-*`) ⇒ embed chỉ mở trang (không có khung phát).
    static func page(url rawURL: String) -> RichBlock.Embed? {
        let link = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: link), let host = url.host?.lowercased() else { return nil }
        if let id = youTubeId(url) { return youTube(id: id, start: youTubeStart(url)) }
        guard let site = siteName(host) else { return nil }
        return RichBlock.Embed(site: site, pageURL: link, playerURL: "", thumbnail: nil)
    }

    static func siteName(_ host: String) -> String? {
        sites.first { host == $0.host || host.hasSuffix("." + $0.host) }?.name
    }

    // MARK: - YouTube

    static func youTube(id: String, start: Int?) -> RichBlock.Embed {
        let startQuery = start.map { "&start=\($0)" } ?? ""
        return RichBlock.Embed(
            site: "YouTube",
            pageURL: "https://www.youtube.com/watch?v=\(id)" + (start.map { "&t=\($0)" } ?? ""),
            playerURL: "https://www.youtube.com/embed/\(id)?playsinline=1\(startQuery)",
            thumbnail: "https://img.youtube.com/vi/\(id)/hqdefault.jpg"
        )
    }

    /// Mã video từ `/embed/<id>`, `/shorts/<id>`, `/live/<id>`, `youtu.be/<id>`, `watch?v=<id>`.
    static func youTubeId(_ url: URL) -> String? {
        guard let host = url.host?.lowercased(), siteName(host) == "YouTube" else { return nil }
        let parts = url.path.split(separator: "/").map(String.init)
        var candidate: String?
        if host.hasSuffix("youtu.be") {
            candidate = parts.first
        } else if let index = parts.firstIndex(where: { ["embed", "shorts", "live", "v"].contains($0) }), index + 1 < parts.count {
            candidate = parts[index + 1]
        } else {
            candidate = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "v" })?.value
        }
        guard let id = candidate, id.count >= 6, id.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) else {
            return nil
        }
        return id
    }

    private static func youTubeStart(_ url: URL) -> Int? {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let raw = items.first(where: { $0.name == "start" || $0.name == "t" })?.value else { return nil }
        return Int(raw.trimmingCharacters(in: CharacterSet(charactersIn: "s")))
    }

    // MARK: - s9e (XenForo / voz)

    /// `s9e.github.io/iframe/2/<site>.min.html#<id>`: YouTube ⇒ khung YouTube thật; site quen khác ⇒ giữ khung s9e.
    private static func s9eEmbed(_ url: URL) -> RichBlock.Embed? {
        let file = url.lastPathComponent.lowercased()
        let site = String(file.split(separator: ".").first ?? "")
        let id = url.fragment ?? ""
        if site == "youtube", !id.isEmpty {
            let videoId = String(id.split(separator: ":").first ?? Substring(id))
            return youTube(id: videoId, start: nil)
        }
        guard !site.isEmpty, let name = sites.first(where: { $0.host.hasPrefix(site) })?.name else { return nil }
        return RichBlock.Embed(site: name, pageURL: url.absoluteString, playerURL: url.absoluteString, thumbnail: nil)
    }
}
