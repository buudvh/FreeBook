import Foundation

/// Công tắc **chung mọi truyện** "Thêm địa danh / tổ chức bằng model nhận tên" của Lọc name local (mặc định tắt: chạy
/// model trên máy chậm hơn gắn nhãn LAC — chưa đo; bật lần đầu tải ~33 MB). Khoá chữ thường không dấu chấm ⇒
/// `BackupSettingsArchiver` tự gói.
enum LocalNameFilterNERSwitch {
    static let key = "localNameFilterNERModelOn"

    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}
