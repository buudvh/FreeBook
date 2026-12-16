import CommonCrypto
import CryptoKit
import Foundation

/// Giải mã script extension bị mã hoá theo scheme của định dạng tiện ích gốc.
///
/// Scheme đã đối chứng với dữ liệu thật (xem `Docs/Plans/2026-10-15-plan-extension-script-decoder.md`):
/// 1. Ba token `x0P1Xx` / `x0P2Xx` / `x0P3Xx` lần lượt thay cho `+` `/` `=`, mỗi token ứng đúng **1 ký tự**
///    (kiểm chứng: `độ dài − 5×số_token ≡ 0 (mod 4)` trên cả 10/10 file).
/// 2. Phần còn lại là Base64 của ciphertext **AES-256-CBC**, IV 16 byte `0x00`, padding PKCS#7.
/// 3. Key = `SHA256(MD5(salt + source + author) dạng hex)` (`salt` ở mục Hằng số).
///
/// **v1 chỉ hỗ trợ đúng biến thể trên** (quyết định đã chốt): không thử ma trận biến thể key,
/// không giải nén payload — công cụ mã hoá chính thức của định dạng gốc mã hoá JS thô chứ không nén.
///
/// **Hai định dạng** đều được nhận ra sau bước bỏ token + Base64:
/// - **v1** (định dạng gốc): AES-256-CBC như mục 1–3 ở trên.
/// - **v2** (định dạng mã hoá mới, 4 byte đầu `a7 e4 1d 02`): AES-256-CTR + HMAC-SHA256 + stream mask,
///   chi tiết ở `ExtensionScriptDecoderV2` và `Docs/Plans/2026-12-16-plan-extension-decoder-v2.md`.
///
/// Họ header `a7 e4 1d` với version khác `0x02` vẫn ném lỗi riêng (`unsupportedFormatErrorCode`, kiểm bằng
/// `isUnsupportedFormat(_:)`) để UI báo rõ, thay vì rơi xuống AES-CBC rồi báo nhầm "metadata.source/author đã bị sửa".
enum ExtensionScriptDecoder {

    // MARK: - Hằng số

    /// Salt cố định của định dạng gốc khi sinh key (dựng từ mảng byte để không ghi chuỗi gốc trong source).
    private static let salt = String(
        decoding: [0x63, 0x6F, 0x6D, 0x2E, 0x76, 0x62, 0x6F, 0x6F, 0x6B, 0x2E, 0x61, 0x70, 0x70] as [UInt8],
        as: UTF8.self
    )

    /// Token trong chuỗi mã hoá, theo đúng thứ tự thay thế.
    private static let tokens: [(token: String, replacement: String)] = [
        ("x0P1Xx", "+"),
        ("x0P2Xx", "/"),
        ("x0P3Xx", "="),
    ]

    /// Dấu hiệu nhận biết JavaScript — dùng để phát hiện key sai (giải mã ra rác).
    private static let jsMarkers = ["function", "var ", "let ", "const ", "load(", "return", "Response"]

    /// Kích thước block AES. Bọc `Int(...)` vì macro của CommonCrypto có thể được import thành `Int32`.
    private static let aesBlockSize = Int(kCCBlockSizeAES128)

    private static let errorDomain = "ExtensionScriptDecoder"

    /// Mã lỗi của "định dạng mã hoá mới chưa hỗ trợ" (version khác `0x02`) — khác `-1` của mọi lỗi giải mã khác.
    static let unsupportedFormatErrorCode = -2

    // MARK: - API

    /// `error` (hoặc lỗi gốc nằm trong `NSUnderlyingErrorKey`, kể cả khi bị bọc nhiều lớp) là lỗi "định dạng mã
    /// hoá mới" của `decodeScripts`.
    static func isUnsupportedFormat(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == errorDomain, nsError.code == unsupportedFormatErrorCode { return true }
        guard let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error else { return false }
        return isUnsupportedFormat(underlying)
    }

    /// Giải mã tại chỗ mọi script bị mã hoá trong thư mục extension.
    ///
    /// - Ghi đè nội dung file script bằng bản plaintext, **giữ nguyên tên file** ⇒ bản đồ `script`
    ///   trong `plugin.json` không phải sửa, runtime và editor đọc như extension thường.
    /// - Đặt cờ `encrypt` về `false` để đánh dấu thư mục đã là bản rõ.
    /// - Ném lỗi khi gặp file **chắc chắn** bị mã hoá (có token, hoặc khớp định dạng mã hoá mới) mà không giải được ⇒ luồng cài dừng
    ///   và báo lỗi, thay vì cài một extension chắc chắn hỏng lúc chạy.
    /// - Trả về số file đã giải mã; `0` nghĩa là extension không mã hoá (không làm gì).
    @discardableResult
    static func decodeScripts(in folder: URL) throws -> Int {
        let pluginUrl = folder.appendingPathComponent("plugin.json")
        guard let pluginData = try? Data(contentsOf: pluginUrl),
              let plugin = try? JSONSerialization.jsonObject(with: pluginData) as? [String: Any] else {
            return 0
        }

        // `plugin.json` chuẩn bọc metadata trong `metadata`; record của app có thể để phẳng ở root.
        let meta = (plugin["metadata"] as? [String: Any]) ?? plugin
        let source = (meta["source"] as? String) ?? ""
        let author = (meta["author"] as? String) ?? ""
        let encryptFlag = isEncryptFlagOn(meta: meta, plugin: plugin)

        var pending: [(url: URL, raw: String, hasTokens: Bool)] = []
        for fileUrl in scriptFiles(in: folder) {
            guard let raw = try? String(contentsOf: fileUrl, encoding: .utf8) else { continue }
            let hasTokens = tokens.contains { raw.contains($0.token) }
            // Không có token và nội dung đã là JS ⇒ file thường, bỏ qua.
            guard hasTokens || (encryptFlag && !looksLikeJS(raw)) else { continue }
            pending.append((url: fileUrl, raw: raw, hasTokens: hasTokens))
        }
        guard !pending.isEmpty else { return 0 }

        guard !source.isEmpty || !author.isEmpty else {
            throw failure("plugin.json thieu metadata.source/author nen khong sinh duoc key giai ma")
        }
        let key = deriveKey(source: source, author: author)

        var decodedCount = 0
        for item in pending {
            do {
                let plain = try decrypt(item.raw, key: key, source: source, author: author, fileName: item.url.lastPathComponent)
                try plain.write(to: item.url, atomically: true, encoding: .utf8)
                decodedCount += 1
            } catch {
                // Không có token ⇒ chỉ là phỏng đoán theo cờ `encrypt`, chưa đủ căn cứ để chặn cài — trừ khi đã
                // khớp họ header định dạng mã hoá mới: khi đó chắc chắn là script mã hoá mà app chưa đọc được.
                guard item.hasTokens || isUnsupportedFormat(error) else { continue }
                throw error
            }
        }

        if decodedCount > 0, encryptFlag {
            clearEncryptFlag(pluginUrl: pluginUrl, plugin: plugin)
        }
        return decodedCount
    }

    // MARK: - Giải mã

    /// Sinh key AES-256 theo công thức của định dạng gốc: `SHA256(MD5(salt + source + author) dạng hex)`.
    ///
    /// MD5 ở đây **không** phải để bảo mật mà là bước trộn chuỗi do định dạng gốc quy định;
    /// bản thân AES-256 mới là phần mã hoá. Dùng `Insecure.MD5` của CryptoKit cho khớp
    /// `Sources/Common/Extensions/String+Crypto.swift:8`.
    private static func deriveKey(source: String, author: String) -> Data {
        let payload = Data((salt + source + author).utf8)
        let md5Hex = Insecure.MD5.hash(data: payload)
            .map { String(format: "%02hhx", $0) }
            .joined()
        return Data(SHA256.hash(data: Data(md5Hex.utf8)))
    }

    /// Bỏ token về ký tự gốc, Base64-decode rồi chọn nhánh giải mã theo header (v2 hoặc v1 CBC); kiểm tra kết quả phải là JavaScript.
    private static func decrypt(_ raw: String, key: Data, source: String, author: String, fileName: String) throws -> String {
        let base64 = unescape(raw).filter { !$0.isWhitespace }
        guard let cipher = Data(base64Encoded: base64) else {
            throw failure("\(fileName): noi dung sau khi bo token khong phai Base64 hop le")
        }
        // Họ header định dạng mã hoá mới: `a7 e4 1d <version>`. Version `0x02` dùng decoder v2; version khác
        // vẫn ném lỗi riêng để UI báo "chưa đọc được" thay vì rơi xuống AES-CBC rồi báo nhầm metadata.
        if cipher.starts(with: ExtensionScriptDecoderV2.headerPrefix) {
            if ExtensionScriptDecoderV2.isV2(cipher) {
                return try ExtensionScriptDecoderV2.decrypt(cipher, source: source, author: author, fileName: fileName)
            }
            throw unsupportedFormatError(fileName: fileName)
        }
        guard !cipher.isEmpty, cipher.count % aesBlockSize == 0 else {
            throw failure("\(fileName): do dai ciphertext (\(cipher.count) byte) khong chia het cho 16")
        }

        let plain = try aesCBCDecrypt(cipher, key: key)
        guard let text = String(data: plain, encoding: .utf8), looksLikeJS(text) else {
            throw failure("\(fileName): giai ma ra du lieu khong phai JavaScript — nhieu kha nang metadata.source/author trong plugin.json da bi sua sau khi ma hoa")
        }
        return text
    }

    /// Lỗi "định dạng mã hoá mới nhưng version chưa hỗ trợ" (`unsupportedFormatErrorCode`).
    private static func unsupportedFormatError(fileName: String) -> NSError {
        NSError(domain: errorDomain, code: unsupportedFormatErrorCode, userInfo: [
            NSLocalizedDescriptionKey: "\(fileName): tiện ích dùng định dạng mã hoá mới, Tàng Công Các chưa đọc được"
        ])
    }

    /// Thay `x0P1Xx` / `x0P2Xx` / `x0P3Xx` về `+` `/` `=`.
    private static func unescape(_ raw: String) -> String {
        var out = raw
        for entry in tokens {
            out = out.replacingOccurrences(of: entry.token, with: entry.replacement)
        }
        return out
    }

    /// AES-256-CBC với IV 16 byte `0x00`; PKCS#7 do CommonCrypto tự bỏ khi `CCCrypt`.
    ///
    /// CryptoKit không có AES-CBC (chỉ GCM/ChaChaPoly) nên phải dùng CommonCrypto.
    private static func aesCBCDecrypt(_ cipher: Data, key: Data) throws -> Data {
        let zeroIV = Data(repeating: 0, count: aesBlockSize)
        var out = Data(count: cipher.count + aesBlockSize)
        var moved = 0

        let status = out.withUnsafeMutableBytes { outBuffer -> CCCryptorStatus in
            cipher.withUnsafeBytes { cipherBuffer -> CCCryptorStatus in
                key.withUnsafeBytes { keyBuffer -> CCCryptorStatus in
                    zeroIV.withUnsafeBytes { ivBuffer -> CCCryptorStatus in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBuffer.baseAddress,
                            key.count,
                            ivBuffer.baseAddress,
                            cipherBuffer.baseAddress,
                            cipher.count,
                            outBuffer.baseAddress,
                            outBuffer.count,
                            &moved
                        )
                    }
                }
            }
        }

        guard status == kCCSuccess else {
            throw failure("AES-256-CBC giai ma that bai (CCCrypt status \(status))")
        }
        out.removeSubrange(moved..<out.count)
        return out
    }

    // MARK: - Nhận dạng

    /// Cờ `encrypt` nằm trong `metadata` (bản ZIP chuẩn) hoặc ở root (record của app).
    private static func isEncryptFlagOn(meta: [String: Any], plugin: [String: Any]) -> Bool {
        if let value = meta["encrypt"] as? Bool { return value }
        if let value = plugin["encrypt"] as? Bool { return value }
        return false
    }

    /// Nội dung đã là JavaScript (bản rõ) hay chưa. Dùng chung với `ExtensionScriptDecoderV2`.
    static func looksLikeJS(_ text: String) -> Bool {
        if jsMarkers.contains(where: { text.contains($0) }) { return true }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first, let last = trimmed.last else { return false }
        return (first == "[" && last == "]") || (first == "{" && last == "}")
    }

    /// Mọi file `.js` trong thư mục extension, kể cả thư mục con (`src/`).
    private static func scriptFiles(in folder: URL) -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey]
        ) else { return [] }

        var files: [URL] = []
        for case let url as URL in enumerator where url.pathExtension.lowercased() == "js" {
            files.append(url)
        }
        return files.sorted { $0.path < $1.path }
    }

    // MARK: - Ghi cờ

    /// Đặt `encrypt = false` trong `plugin.json` để đánh dấu thư mục đã là bản rõ.
    ///
    /// Ưu tiên sửa đúng chữ của cờ, giữ nguyên phần còn lại của file: ghi lại bằng `JSONSerialization` làm mất thứ tự
    /// khoá, mà màn Cấu hình hiện các mục `config` theo thứ tự tác giả viết (`ExtensionConfigView`). Không khớp mẫu
    /// hoặc kết quả không còn là JSON hợp lệ ⇒ ghi lại cả file như cũ.
    private static func clearEncryptFlag(pluginUrl: URL, plugin: [String: Any]) {
        if let text = try? String(contentsOf: pluginUrl, encoding: .utf8) {
            let flipped = text.replacingOccurrences(
                of: #""encrypt"\s*:\s*true"#,
                with: "\"encrypt\": false",
                options: .regularExpression
            )
            if flipped != text,
               let flippedData = flipped.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: flippedData)) != nil {
                do {
                    try flippedData.write(to: pluginUrl, options: .atomic)
                    return
                } catch {
                    AppLogger.shared.log("❌ [ExtensionScriptDecoder] Không ghi được cờ encrypt vào plugin.json: \(error.localizedDescription)")
                }
            }
        }

        var updated = plugin
        if var metaDict = updated["metadata"] as? [String: Any], metaDict["encrypt"] != nil {
            metaDict["encrypt"] = false
            updated["metadata"] = metaDict
        }
        if updated["encrypt"] != nil { updated["encrypt"] = false }

        guard let data = try? JSONSerialization.data(
            withJSONObject: updated,
            options: [.prettyPrinted, .sortedKeys]
        ) else { return }
        try? data.write(to: pluginUrl)
    }

    // MARK: - Lỗi

    /// Không khai báo type `Error` riêng để giữ luật 1 type top level mỗi file. Dùng chung với `ExtensionScriptDecoderV2`.
    static func failure(_ message: String) -> NSError {
        NSError(domain: errorDomain, code: -1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
