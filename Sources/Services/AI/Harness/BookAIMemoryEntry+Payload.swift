import Foundation

/// Mục ghi nhớ đi trong `AIHarnessAction.payload` (chờ người dùng duyệt) rồi dựng lại lúc ghi.
extension BookAIMemoryEntry {
    var payload: [String: String] {
        var values = ["kind": kind.rawValue, "subject": subject, "text": text, "quote": quote]
        values["chapterIndex"] = chapterIndex.map(String.init)
        return values
    }

    init?(payload: [String: String]) {
        guard let subject = payload["subject"], let text = payload["text"], !text.isEmpty else { return nil }
        self.init(
            kind: payload["kind"].flatMap(Kind.init(rawValue:)) ?? .note,
            subject: subject,
            text: text,
            quote: payload["quote"] ?? "",
            chapterIndex: payload["chapterIndex"].flatMap(Int.init)
        )
    }
}
