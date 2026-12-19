import Foundation

/// Chọn giọng trong **sheet Giọng đọc offline gom** (1.3.1397): chạm một giọng của trình
/// khác trình đọc hiện tại thì đổi trình + giọng **nguyên tử** — ghi lựa chọn của trình
/// đích trước (`storeSelection`, đúng đường chọn giọng cũ của trình đó: trình đọc chưa
/// phải nó thì chỉ ghi khoá giọng đã lưu), rồi gán `tool` để `tool.didSet` nạp tham số
/// theo giọng vừa ghi, bỏ phần đệm và nạp sẵn engine mới. Khuôn `selectVieNeuVoice`.
///
/// Đang áp giọng riêng theo truyện mà trình đích chưa được sao khoá: sao khoá **trước**
/// khi ghi lựa chọn — để `tool.didSet` sao thì đã muộn, rời truyện sẽ trả giọng vừa chọn
/// làm giọng chung (cùng lý do ở `selectVieNeuVoice`).
extension TTSManager {
    func selectOfflineVoice(tool newTool: String, storeSelection: () -> Void) {
        if tool != newTool {
            TTSBookVoiceStore.shared.backUpKeysIfNeeded(forTool: newTool)
        }
        storeSelection()
        if tool != newTool {
            AppLogger.shared.log("[TTSRoute] sheet gom: doi trinh doc \(tool) -> \(newTool)")
            tool = newTool
        }
    }
}
