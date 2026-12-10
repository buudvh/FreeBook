import SwiftUI

/// Hàng "Tự động xoá truyện lâu không đọc" của màn Dung lượng, ngay dưới "Tự động dọn" (1.3.1262, anh Bửu duyệt mockup
/// https://claude.ai/artifact/XSnn6HKC2A2JaSqascuib6 khung 6 — trước là một hàng ở Cài đặt › Thư viện): lối vào
/// `StaleBookCleanupSettingsView`, chữ phụ là trạng thái. Cùng khuôn `StorageAutoCleanupRow`; đọc `@AppStorage` đúng khoá
/// của `StaleBookCleanupPolicy` (mặc định tắt như màn cài đặt) nên quay về là thấy giá trị mới.
struct StaleBookCleanupRow: View {
    @AppStorage(StaleBookCleanupPolicy.enabledKey) private var isEnabled = false
    @AppStorage(StaleBookCleanupPolicy.inactiveDaysKey) private var inactiveDays = StaleBookCleanupPolicy.defaultInactiveDays

    var body: some View {
        NavigationLink(destination: StaleBookCleanupSettingsView()) {
            HStack(spacing: 10) {
                Image(systemName: "trash.circle")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("Tự động xoá truyện lâu không đọc")
                    .font(.subheadline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(isEnabled ? "Quá \(inactiveDays) ngày" : "Tắt")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}
