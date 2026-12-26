import SwiftUI

/// Vòng đời của màn đọc truyện tranh: giữ màn sáng, dọn dẹp khi rời màn (không phải khi chỉ bị che).
extension ComicReaderView {
    /// Qua `ScreenIdleTimerLock` (dùng chung với trình phát video): rời màn chỉ trả phần của màn này — video đang
    /// phát trên màn khác vẫn giữ màn sáng, và giá trị gốc không bị ghi đè chéo. Gọi lặp (đóng trình xem phóng to) an toàn.
    func handleAppear() {
        coverLease.cancel()
        ScreenIdleTimerLock.acquire(ObjectIdentifier(viewModel))
    }

    /// Màn toàn màn mở từ đây (trình xem phóng to, trình duyệt "Mở link lỗi", Chi tiết đẩy vào, công cụ ở
    /// `ComicTranslationToolsModifier`, trình duyệt tra cứu của panel Dịch) đang che — màn đọc vẫn sống, hoãn dọn dẹp.
    private var isCovered: Bool {
        zoomTarget != nil || openingErrorLink != nil || bookDetailUrl != nil || toolCoversReader
            || definitionRequest?.routes.lookup != nil
    }

    func handleDisappear() {
        if isCovered {
            coverLease.postpone { [viewModel, titleTranslationTask] in
                Self.tearDown(viewModel: viewModel, titleTask: titleTranslationTask)
            }
        } else {
            Self.tearDown(viewModel: viewModel, titleTask: titleTranslationTask)
        }
    }

    private static func tearDown(viewModel: ComicReaderViewModel, titleTask: Task<Void, Never>?) {
        ScreenIdleTimerLock.release(ObjectIdentifier(viewModel))
        titleTask?.cancel()
        viewModel.shutdown()
    }
}
