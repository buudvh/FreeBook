import CryptoKit
import Foundation

/// Mã hoá file trước khi lên Drive. Mỗi file một khoá riêng dẫn từ khoá gốc + muối ngẫu nhiên; nội dung chia khung 4 MB,
/// mỗi khung AES-256-GCM.
///
/// ```text
/// "FBMEDIA1" (8) | muối (32) | số byte gốc, UInt64 big-endian (8) | khung 0 | khung 1 | …
/// khung = dữ liệu mã hoá + tag 16 byte
/// ```
///
/// - Nonce = số thứ tự khung + cờ khung cuối, header là dữ liệu xác thực kèm theo ⇒ đổi chỗ, cắt cụt hay sửa khung nào
///   cũng bị phát hiện.
/// - Mã hoá lại cùng file với cùng muối ra đúng từng byte ⇒ tải lên tiếp từ giữa được. Nội dung file đổi thì **bắt buộc**
///   muối mới (không bao giờ dùng lại nonce cho dữ liệu khác).
struct MediaBackupCipher: Sendable {
    enum Failure: LocalizedError {
        case damaged
        case unreadableSource

        var errorDescription: String? {
            switch self {
            case .damaged: return "File trên Drive hỏng hoặc không mở được bằng mật khẩu đang dùng"
            case .unreadableSource: return "Không đọc được file trên máy"
            }
        }
    }

    static let frameSize: Int64 = 4 * 1024 * 1024
    static let headerSize = 48
    private static let tagSize: Int64 = 16
    private static let magic = Data("FBMEDIA1".utf8)

    let header: Data
    let plainSize: Int64
    private let key: SymmetricKey

    // MARK: - Tạo

    init(masterKey: SymmetricKey, salt: Data, plainSize: Int64) {
        var header = Self.magic
        header.append(salt)
        withUnsafeBytes(of: UInt64(plainSize).bigEndian) { header.append(contentsOf: $0) }
        self.header = header
        self.plainSize = plainSize
        self.key = Self.fileKey(masterKey: masterKey, salt: salt)
    }

    /// Đọc header của file trên Drive.
    init(masterKey: SymmetricKey, header: Data) throws {
        let bytes = Data(header)
        guard bytes.count == Self.headerSize, bytes.prefix(8) == Self.magic else { throw Failure.damaged }
        let size = bytes.suffix(8).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard size > 0, size < UInt64(1) << 50 else { throw Failure.damaged }
        self.header = bytes
        self.plainSize = Int64(size)
        self.key = Self.fileKey(masterKey: masterKey, salt: Data(bytes[8..<40]))
    }

    static func makeSalt() -> Data {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
    }

    private static func fileKey(masterKey: SymmetricKey, salt: Data) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(
            inputKeyMaterial: masterKey, salt: salt, info: Data("freebook-media-file".utf8), outputByteCount: 32
        )
    }

    // MARK: - Kích thước

    var frameCount: Int64 { (plainSize + Self.frameSize - 1) / Self.frameSize }
    var encryptedSize: Int64 { Int64(Self.headerSize) + plainSize + frameCount * Self.tagSize }

    /// Vùng byte của một khung trong file mã hoá.
    func encryptedRange(ofFrame index: Int64) -> Range<Int64> {
        let start = Int64(Self.headerSize) + index * (Self.frameSize + Self.tagSize)
        return start..<(start + plainLength(ofFrame: index) + Self.tagSize)
    }

    private func plainLength(ofFrame index: Int64) -> Int64 {
        min(Self.frameSize, plainSize - index * Self.frameSize)
    }

    // MARK: - Mã hoá / giải mã khung

    func seal(_ plain: Data, frame index: Int64) throws -> Data {
        let box = try AES.GCM.seal(plain, using: key, nonce: nonce(frame: index), authenticating: header)
        return box.ciphertext + box.tag
    }

    func open(_ encrypted: Data, frame index: Int64) throws -> Data {
        let bytes = Data(encrypted)
        guard Int64(bytes.count) == plainLength(ofFrame: index) + Self.tagSize else { throw Failure.damaged }
        do {
            let box = try AES.GCM.SealedBox(
                nonce: nonce(frame: index),
                ciphertext: bytes.dropLast(Int(Self.tagSize)),
                tag: bytes.suffix(Int(Self.tagSize))
            )
            return try AES.GCM.open(box, using: key, authenticating: header)
        } catch {
            throw Failure.damaged
        }
    }

    /// Các byte `[offset, offset + length)` của file mã hoá, dựng tại chỗ từ file gốc.
    func encryptedBytes(from source: FileHandle, offset: Int64, length: Int64) throws -> Data {
        let end = min(offset + length, encryptedSize)
        var result = Data()
        var position = offset
        if position < Int64(Self.headerSize) {
            let headerEnd = min(end, Int64(Self.headerSize))
            result.append(header[Int(position)..<Int(headerEnd)])
            position = headerEnd
        }
        while position < end {
            let index = (position - Int64(Self.headerSize)) / (Self.frameSize + Self.tagSize)
            let range = encryptedRange(ofFrame: index)
            try source.seek(toOffset: UInt64(index * Self.frameSize))
            let wanted = Int(plainLength(ofFrame: index))
            guard let plain = try source.read(upToCount: wanted), plain.count == wanted else { throw Failure.unreadableSource }
            let sealed = try seal(plain, frame: index)
            let from = Int(position - range.lowerBound)
            let to = Int(min(end, range.upperBound) - range.lowerBound)
            result.append(sealed[(sealed.startIndex + from)..<(sealed.startIndex + to)])
            position = range.lowerBound + Int64(to)
        }
        return result
    }

    private func nonce(frame index: Int64) throws -> AES.GCM.Nonce {
        var bytes = Data(count: 3)
        bytes.append(index == frameCount - 1 ? 1 : 0)
        withUnsafeBytes(of: UInt64(index).bigEndian) { bytes.append(contentsOf: $0) }
        return try AES.GCM.Nonce(data: bytes)
    }

    // MARK: - Mô tả file

    /// Tên file trên Drive và khoá tra: băm có khoá, không đoán ngược ra tên phim được.
    static func opaqueName(for key: String, masterKey: SymmetricKey) -> String {
        let nameKey = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: masterKey, info: Data("freebook-media-name".utf8), outputByteCount: 32
        )
        return HMAC<SHA256>.authenticationCode(for: Data(key.utf8), using: nameKey)
            .prefix(20).map { String(format: "%02x", $0) }.joined()
    }

    static func sealMetadata(_ metadata: MediaBackupMetadata, masterKey: SymmetricKey) throws -> String {
        let box = try AES.GCM.seal(try JSONEncoder().encode(metadata), using: metadataKey(masterKey))
        guard let combined = box.combined else { throw Failure.damaged }
        return combined.base64EncodedString()
    }

    /// `nil` khi file được mã hoá bằng khoá khác.
    static func openMetadata(_ text: String, masterKey: SymmetricKey) -> MediaBackupMetadata? {
        guard let data = Data(base64Encoded: text),
              let box = try? AES.GCM.SealedBox(combined: data),
              let plain = try? AES.GCM.open(box, using: metadataKey(masterKey)) else { return nil }
        return try? JSONDecoder().decode(MediaBackupMetadata.self, from: plain)
    }

    private static func metadataKey(_ masterKey: SymmetricKey) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: masterKey, info: Data("freebook-media-meta".utf8), outputByteCount: 32)
    }
}
