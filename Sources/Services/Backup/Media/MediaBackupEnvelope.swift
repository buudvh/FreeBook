import CommonCrypto
import CryptoKit
import Foundation

/// Khoá gốc đã bọc bằng mật khẩu người dùng đặt (`khoa.json` trên Drive). Không có mật khẩu thì file này vô dụng.
///
/// Đổi mật khẩu chỉ bọc lại khoá gốc, các file đã lên Drive giữ nguyên.
struct MediaBackupEnvelope: Codable, Sendable, Equatable {
    enum Failure: LocalizedError {
        case wrongPassword
        case unsupported
        case derivation

        var errorDescription: String? {
            switch self {
            case .wrongPassword: return "Mật khẩu không đúng"
            case .unsupported: return "File khoá trên Drive do bản app mới hơn tạo, hãy cập nhật app"
            case .derivation: return "Không tạo được khoá từ mật khẩu"
            }
        }
    }

    static let minimumPasswordLength = 8
    private static let currentVersion = 1
    private static let defaultIterations = 600_000
    /// File khoá trên Drive có thể bị sửa: chặn số vòng vô lý làm treo máy.
    private static let allowedIterations = 100_000...5_000_000

    let version: Int
    let iterations: Int
    let salt: Data
    let wrappedKey: Data

    /// Nặng (~1 giây) ⇒ gọi ngoài main.
    static func wrap(_ masterKey: SymmetricKey, password: String) throws -> MediaBackupEnvelope {
        let salt = MediaBackupCipher.makeSalt()
        let wrappingKey = try derive(password: password, salt: salt, iterations: defaultIterations)
        let plain = masterKey.withUnsafeBytes { Data($0) }
        guard let combined = try AES.GCM.seal(plain, using: wrappingKey).combined else { throw Failure.derivation }
        return MediaBackupEnvelope(
            version: currentVersion, iterations: defaultIterations, salt: salt, wrappedKey: combined
        )
    }

    /// Nặng (~1 giây) ⇒ gọi ngoài main.
    func unwrap(password: String) throws -> SymmetricKey {
        guard version == Self.currentVersion, Self.allowedIterations.contains(iterations) else { throw Failure.unsupported }
        let wrappingKey = try Self.derive(password: password, salt: salt, iterations: iterations)
        guard let box = try? AES.GCM.SealedBox(combined: wrappedKey),
              let plain = try? AES.GCM.open(box, using: wrappingKey), plain.count == 32 else {
            throw Failure.wrongPassword
        }
        return SymmetricKey(data: plain)
    }

    private static func derive(password: String, salt: Data, iterations: Int) throws -> SymmetricKey {
        // Cùng một mật khẩu có dấu gõ ở hai máy phải ra cùng byte.
        let secret = Array(password.precomposedStringWithCanonicalMapping.utf8)
        let keyLength = 32
        var output = [UInt8](repeating: 0, count: keyLength)
        let status = secret.withUnsafeBytes { secretBytes in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                secretBytes.bindMemory(to: CChar.self).baseAddress, secret.count,
                [UInt8](salt), salt.count,
                CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations),
                &output, keyLength
            )
        }
        guard status == Int32(kCCSuccess) else { throw Failure.derivation }
        return SymmetricKey(data: output)
    }
}
