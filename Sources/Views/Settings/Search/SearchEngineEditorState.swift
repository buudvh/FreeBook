import Observation

/// Sheet Thêm / Sửa công cụ tra cứu của `SearchEnginesConfigView`: cờ mở + chữ đang gõ. Màn đó hay mở chồng trên panel Dịch,
/// nên nơi mở giữ trạng thái này **ngoài** sheet để sheet cấu hình có bị dựng lại thì ô đang gõ vẫn còn.
@Observable
final class SearchEngineEditorState {
    var isPresented = false
    var editingEngine: SearchEngine?
    var name = ""
    var template = ""

    func begin(_ engine: SearchEngine?) {
        editingEngine = engine
        name = engine?.name ?? ""
        template = engine?.urlTemplate ?? ""
        isPresented = true
    }
}
