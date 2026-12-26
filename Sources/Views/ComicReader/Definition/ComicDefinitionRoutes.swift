import Foundation
import Observation

/// Cờ các sheet / màn con của panel Dịch (`ComicDefinitionSheet`), sống trong `Request` do màn mở panel giữ. Để `@State`
/// trong panel thì panel bị SwiftUI dựng lại (trang đọc vẽ lại bên dưới) là mất cờ ⇒ màn con đang mở tự đóng.
@Observable
final class ComicDefinitionRoutes {
    var showsManageDefinitions = false
    var ruleEditorMode: QuickTranslationRuleEditorSheet.Mode?
    var showsSearchEngines = false
    var lookup: ReaderLookupRoute?
    let searchEngineEditor = SearchEngineEditorState()
}
