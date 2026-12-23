import Combine
import SwiftUI

extension View {
    /// Toast kết quả "Gộp vào Từ Điển Chung", gắn ở **màn gốc** (`MainTabView`, 1.3.1412). Trước đó nằm ở `DictionaryHubView`
    /// nên gộp xong lúc đã rời màn Từ điển thì không có toast, cũng không có dòng nào ở màn Thông báo.
    ///
    /// Cùng khuôn với notice của `ModelDownloadCenter` ở `MainTabView`: `@Published` phát lúc willSet nên sang lượt main kế
    /// tiếp mới đọc lại và xoá; đã bị nơi khác xử lý thì thôi.
    @MainActor
    func dictionaryMergeToast() -> some View {
        onReceive(DictionaryMergeTask.shared.$lastNotice.compactMap { $0 }.receive(on: DispatchQueue.main)) { notice in
            guard DictionaryMergeTask.shared.lastNotice == notice else { return }
            ToastManager.shared.show(message: notice.message, type: notice.isError ? .error : .success)
            DictionaryMergeTask.shared.clearNotice()
        }
    }
}
