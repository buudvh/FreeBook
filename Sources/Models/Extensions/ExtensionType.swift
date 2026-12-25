import Foundation

public enum ExtensionType {
    public static let novel = "novel"
    public static let chineseNovel = "chinese_novel"
    public static let comic = "comic"
    public static let video = "video"
    public static let tts = "tts"
    /// Tiện ích lấy bộ name (`search.js` tuỳ chọn + `name.js`) — loại riêng của Tàng Công Các, `ExtensionManager+NameSource`.
    public static let name = "name"
    /// Công cụ cho Trợ lý AI: `tools` + `needs` trong `plugin.json`, không có script nội dung (`AIExtensionToolManifest`).
    public static let tool = "tool"
    public static let forum = "forum"
    public static let news = "news"
}
