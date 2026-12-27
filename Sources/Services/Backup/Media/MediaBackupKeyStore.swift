import CryptoKit
import Foundation
import Security

/// Khoá gốc đã mở của máy này, trong Keychain (file được bảo vệ khi Keychain không dùng được, như `TelegramTokenStore`).
/// Không log, không vào bản sao lưu.
enum MediaBackupKeyStore {
    struct Stored: Codable, Sendable {
        let masterKey: Data
        /// Bản bọc mật khẩu đi cùng: khác bản trên Drive ⇒ khoá này không phải của tài khoản Drive đang dùng.
        let envelope: MediaBackupEnvelope

        var key: SymmetricKey { SymmetricKey(data: masterKey) }
    }

    static let fallbackFileName = ".media_backup_key"
    private static let service = "com.raikiri1498.FreeBook.mediaBackup"
    private static let account = "masterKey"

    static func save(key: SymmetricKey, envelope: MediaBackupEnvelope) throws {
        let stored = Stored(masterKey: key.withUnsafeBytes { Data($0) }, envelope: envelope)
        let data = try JSONEncoder().encode(stored)
        if saveToKeychain(data) {
            try? FileManager.default.removeItem(at: fallbackFileURL)
        } else {
            try data.write(to: fallbackFileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    static func load() -> Stored? {
        guard let data = loadFromKeychain() ?? (try? Data(contentsOf: fallbackFileURL)) else { return nil }
        return try? JSONDecoder().decode(Stored.self, from: data)
    }

    private static var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    private static func saveToKeychain(_ data: Data) -> Bool {
        SecItemDelete(baseQuery as CFDictionary)
        var attributes = baseQuery
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        if status != errSecSuccess {
            AppLogger.shared.log("⚠️ [MediaBackup] Không lưu được khoá vào Keychain (OSStatus \(status)), dùng file dự phòng")
        }
        return status == errSecSuccess
    }

    private static func loadFromKeychain() -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    private static var fallbackFileURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(fallbackFileName, isDirectory: false)
    }
}
