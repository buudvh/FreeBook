import CommonCrypto
import CryptoKit
import Foundation

/// Giải mã script extension theo **định dạng mã hoá mới (v2)**.
///
/// Đối chứng ngược từ `libscript.so` của app đọc truyện gốc bản 1.3.8 (xem `Docs/Plans/2026-12-16-plan-extension-decoder-v2.md`):
/// payload sau khi bỏ token `x0P1Xx/x0P2Xx/x0P3Xx` và Base64-decode có dạng
/// `header(4) = a7 e4 1d 02 || nonce(16) || ciphertext(N) || tag HMAC-SHA256(32)` (tổng >= 52 byte).
///
/// - `baseKey = SHA256(pepper || source.utf8 || author.utf8)`
/// - `info = infoPrefix || source.utf8 || author.utf8` (tiền tố 12 byte ở `infoPrefix`)
/// - `prk = HMAC-SHA256(key: nonce, data: baseKey)`
/// - `encKey = HMAC-SHA256(key: prk, data: info || 0x01)`
/// - `macKey = HMAC-SHA256(key: prk, data: encKey || info || 0x02)`
/// - `tag = HMAC-SHA256(key: macKey, data: header || nonce || ciphertext)`
/// - Bản rõ = `AES-256-CTR(encKey, counter: nonce)` giải `ciphertext`, XOR stream mask, rồi giải nén gzip/zlib nếu có.
///
/// `pepper` / `maskSecret` là hằng số trích từ `.rodata` của `libscript.so` (không phụ thuộc chứng thư APK);
/// nếu app đổi khoá ở bản sau thì chỉ cần thay 2 hằng số này.
enum ExtensionScriptDecoderV2 {

    // MARK: - Hằng số

    /// 3 byte đầu của họ định dạng mã hoá mới (byte thứ 4 là version thuật toán).
    static let headerPrefix = Data([0xA7, 0xE4, 0x1D])

    /// 4 byte mở đầu payload v2: `a7 e4 1d 02`.
    static let header = Data([0xA7, 0xE4, 0x1D, 0x02])

    /// Tiền tố `info` 12 byte (dựng từ mảng byte để không ghi chuỗi gốc trong source).
    private static let infoPrefix = Data([0x76, 0x62, 0x6F, 0x6F, 0x6B, 0x2D, 0x73, 0x72, 0x63, 0x2D, 0x76, 0x32])

    /// 32 byte pepper của bản 1.3.8: `SHA256(rodata[0xb61..0xb69]) XOR (rodata[0xa70..0xa80] || rodata[0xab0..0xac0])`.
    private static var pepper: Data { hexData("a973cd842ce755bffa18d66e9b3288c10da6db4ff7209d69e43f76b229c58ad3") }

    /// 32 byte maskSecret của bản 1.3.8: `SHA256(rodata[0xe70..0xe78]) XOR (rodata[0xa60..0xa70] || rodata[0xb10..0xb20])`.
    private static var maskSecret: Data { hexData("73259fee57f43b69a20dd62e4188641cff5aa336dd0748912a60ceb57ceb12af") }

    private static let headerLength = 4
    private static let nonceLength = 16
    private static let tagLength = 32
    private static let minPayloadLength = 4 + 16 + 32
    private static let aesBlockSize = Int(kCCBlockSizeAES128)
    private static let maskBlockSize = 32

    // MARK: - API

    /// Payload (sau khi bỏ token + Base64) có đúng header v2 `a7 e4 1d 02` hay không.
    static func isV2(_ cipher: Data) -> Bool {
        cipher.starts(with: header)
    }

    /// Giải mã payload v2 đã bỏ token + Base64. Ném lỗi nếu header sai, HMAC sai, hoặc bản rõ không phải JavaScript.
    static func decrypt(_ cipher: Data, source: String, author: String, fileName: String) throws -> String {
        let bytes = [UInt8](cipher)
        guard bytes.count >= minPayloadLength, isV2(cipher) else {
            throw ExtensionScriptDecoder.failure("\(fileName): payload dinh dang ma hoa moi (v2) khong hop le (\(bytes.count) byte)")
        }

        let nonce = Array(bytes[headerLength..<(headerLength + nonceLength)])
        let tag = Data(bytes[(bytes.count - tagLength)..<bytes.count])
        let body = Data(bytes[0..<(bytes.count - tagLength)])
        let ciphertext = Array(bytes[(headerLength + nonceLength)..<(bytes.count - tagLength)])

        let keys = deriveKeys(source: source, author: author, nonce: nonce)

        let expectedTag = Data(HMAC<SHA256>.authenticationCode(for: body, using: SymmetricKey(data: keys.macKey)))
        guard constantTimeEquals(expectedTag, tag) else {
            throw ExtensionScriptDecoder.failure("\(fileName): xac thuc HMAC that bai — metadata.source/author trong plugin.json co the da bi sua sau khi ma hoa")
        }

        let masked = try aesCTRDecrypt(ciphertext, key: keys.encKey, nonce: nonce)
        let unmasked = applyStreamMask(masked, source: source, author: author, nonce: nonce)
        let plain = decompressIfNeeded(unmasked)

        guard let text = String(bytes: plain, encoding: .utf8), ExtensionScriptDecoder.looksLikeJS(text) else {
            throw ExtensionScriptDecoder.failure("\(fileName): giai ma ra du lieu khong phai JavaScript — nhieu kha nang metadata.source/author trong plugin.json da bi sua sau khi ma hoa")
        }
        return text
    }

    // MARK: - Dẫn xuất khoá

    /// Sinh `encKey` (AES-256-CTR) và `macKey` (HMAC-SHA256) từ `pepper`, `source`, `author`, `nonce`.
    private static func deriveKeys(source: String, author: String, nonce: [UInt8]) -> (encKey: Data, macKey: Data) {
        let sourceBytes = Data(source.utf8)
        let authorBytes = Data(author.utf8)

        var baseInput = pepper
        baseInput.append(sourceBytes)
        baseInput.append(authorBytes)
        let baseKey = Data(SHA256.hash(data: baseInput))

        var info = infoPrefix
        info.append(sourceBytes)
        info.append(authorBytes)

        let prk = Data(HMAC<SHA256>.authenticationCode(for: baseKey, using: SymmetricKey(data: Data(nonce))))

        var encInput = info
        encInput.append(0x01)
        let encKey = Data(HMAC<SHA256>.authenticationCode(for: encInput, using: SymmetricKey(data: prk)))

        var macInput = encKey
        macInput.append(info)
        macInput.append(0x02)
        let macKey = Data(HMAC<SHA256>.authenticationCode(for: macInput, using: SymmetricKey(data: prk)))
        return (encKey, macKey)
    }

    // MARK: - AES-256-CTR

    /// AES-256-CTR: counter 16 byte khởi từ `nonce`, là số nguyên 128-bit big-endian tăng 1 mỗi block.
    ///
    /// Cài trực tiếp bằng CommonCrypto ECB trên từng block counter (không dùng `kCCModeCTR`) để khớp chính xác
    /// cách tăng counter của Node/OpenSSL mà phía mã hoá dùng.
    private static func aesCTRDecrypt(_ ciphertext: [UInt8], key: Data, nonce: [UInt8]) throws -> [UInt8] {
        guard nonce.count == aesBlockSize else {
            throw ExtensionScriptDecoder.failure("nonce v2 khong hop le (\(nonce.count) byte)")
        }
        var counter = nonce
        var output = [UInt8]()
        output.reserveCapacity(ciphertext.count)
        var offset = 0
        while offset < ciphertext.count {
            let keystream = try aesECBEncryptBlock(counter, key: key)
            let end = min(offset + aesBlockSize, ciphertext.count)
            for index in offset..<end {
                output.append(ciphertext[index] ^ keystream[index - offset])
            }
            incrementCounter(&counter)
            offset = end
        }
        return output
    }

    /// Mã hoá 1 block 16 byte bằng AES-256-ECB (không padding) để làm keystream cho CTR.
    private static func aesECBEncryptBlock(_ block: [UInt8], key: Data) throws -> [UInt8] {
        let blockData = Data(block)
        var out = Data(count: aesBlockSize)
        var moved = 0
        let status = out.withUnsafeMutableBytes { outBuffer -> CCCryptorStatus in
            blockData.withUnsafeBytes { blockBuffer -> CCCryptorStatus in
                key.withUnsafeBytes { keyBuffer -> CCCryptorStatus in
                    CCCrypt(
                        CCOperation(kCCEncrypt),
                        CCAlgorithm(kCCAlgorithmAES),
                        CCOptions(kCCOptionECBMode),
                        keyBuffer.baseAddress,
                        key.count,
                        nil,
                        blockBuffer.baseAddress,
                        aesBlockSize,
                        outBuffer.baseAddress,
                        outBuffer.count,
                        &moved
                    )
                }
            }
        }
        guard status == kCCSuccess, moved == aesBlockSize else {
            throw ExtensionScriptDecoder.failure("AES-256-CTR (ECB block) that bai (CCCrypt status \(status))")
        }
        return [UInt8](out)
    }

    /// Cộng 1 vào counter 16 byte theo kiểu số nguyên 128-bit big-endian (tràn thì quay về 0).
    private static func incrementCounter(_ counter: inout [UInt8]) {
        var index = counter.count - 1
        while index >= 0 {
            counter[index] = counter[index] &+ 1
            if counter[index] != 0 { break }
            index -= 1
        }
    }

    // MARK: - Stream mask

    /// XOR dữ liệu với keystream sinh từ `maskSecret`, `source`, `author`, `nonce`.
    ///
    /// `maskSeed = SHA256(maskSecret || source || author || nonce)`; block thứ `i` (32 byte) dùng
    /// `SHA256(maskSeed || uint32LE(i))`.
    private static func applyStreamMask(_ data: [UInt8], source: String, author: String, nonce: [UInt8]) -> [UInt8] {
        var seedInput = maskSecret
        seedInput.append(Data(source.utf8))
        seedInput.append(Data(author.utf8))
        seedInput.append(contentsOf: nonce)
        let maskSeed = Data(SHA256.hash(data: seedInput))

        var output = [UInt8](repeating: 0, count: data.count)
        var blockIndex: UInt32 = 0
        var offset = 0
        while offset < data.count {
            var blockInput = maskSeed
            blockInput.append(UInt8(blockIndex & 0xFF))
            blockInput.append(UInt8((blockIndex >> 8) & 0xFF))
            blockInput.append(UInt8((blockIndex >> 16) & 0xFF))
            blockInput.append(UInt8((blockIndex >> 24) & 0xFF))
            let keystream = [UInt8](SHA256.hash(data: blockInput))
            let end = min(offset + maskBlockSize, data.count)
            for index in offset..<end {
                output[index] = data[index] ^ keystream[index - offset]
            }
            blockIndex &+= 1
            offset = end
        }
        return output
    }

    // MARK: - Giải nén

    /// Bản rõ v2 có thể được nén gzip (`1f 8b`) hoặc zlib (`78 9c/da/01`); không nén thì trả nguyên.
    private static func decompressIfNeeded(_ data: [UInt8]) -> [UInt8] {
        if data.count >= 2, data[0] == 0x1F, data[1] == 0x8B {
            if let inflated = try? LegadoInflate.inflate(Data(data), format: .gzip) {
                return [UInt8](inflated.output)
            }
        }
        if data.count >= 2, data[0] == 0x78, data[1] == 0x9C || data[1] == 0xDA || data[1] == 0x01 {
            if let inflated = try? LegadoInflate.inflate(Data(data), format: .zlib) {
                return [UInt8](inflated.output)
            }
        }
        return data
    }

    // MARK: - Tiện ích

    /// So sánh hằng thời gian cho tag HMAC (không thoát sớm ở byte đầu khác nhau).
    private static func constantTimeEquals(_ lhs: Data, _ rhs: Data) -> Bool {
        guard lhs.count == rhs.count else { return false }
        let left = [UInt8](lhs)
        let right = [UInt8](rhs)
        var diff: UInt8 = 0
        for index in 0..<left.count {
            diff |= left[index] ^ right[index]
        }
        return diff == 0
    }

    /// Giải chuỗi hex (không khoảng trắng) thành `Data`.
    private static func hexData(_ hex: String) -> Data {
        var bytes = [UInt8]()
        bytes.reserveCapacity(hex.count / 2)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            if let byte = UInt8(hex[index..<next], radix: 16) {
                bytes.append(byte)
            }
            index = next
        }
        return Data(bytes)
    }
}
