import Foundation

/// Hai công tắc của màn "Phim, nhạc trên Drive". Khoá đi theo bản sao lưu cài đặt.
enum MediaBackupPreferences {
    static let autoUploadKey = "mediaBackupAutoUpload"
    static let wifiOnlyKey = "mediaBackupWifiOnly"

    static var isAutoUploadEnabled: Bool { UserDefaults.standard.object(forKey: autoUploadKey) as? Bool ?? true }
    static var isWifiOnly: Bool { UserDefaults.standard.object(forKey: wifiOnlyKey) as? Bool ?? true }
}
