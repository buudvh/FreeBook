import Foundation

/// **Vai tên / họ** của tên Latin cho nút [Anh] (2026-12-16, anh Bửu: "Đoán tên tiếng anh không đoán đúng trường hợp tên và
/// họ dính nhau", chọn "Tra cả cụm rồi tách theo vai tên"). Học từ chính từ điển chung các khoá dạng "Tên·Họ": chữ Hán, đúng
/// **một** ký tự không phải chữ Hán, chữ Hán (约翰·列侬), có một vế nghĩa đúng hai từ Latin (`John Lennon`). Nửa trái là một
/// **tên**, nửa phải là một **họ**; mỗi cụm nhớ số lần gặp và từ Latin hay gặp nhất. Cụm dính (约翰列侬) chỉ tách khi nửa trái
/// từng làm tên và nửa phải từng làm họ (mỗi nửa ≥ 2 chữ) ⇒ "John Lennon". 阿尔伯塔 (Alberta) không tách vì 阿尔 chưa từng
/// đứng làm tên. Nhiều chỗ cắt đều được ⇒ lấy chỗ có `min(số lần tên, số lần họ)` lớn nhất, bằng nhau thì chỗ cắt sớm hơn.
///
/// Đo trên VP của anh (bản tham chiếu `button_ref.py`, 1,45 triệu mục, học được 1.543 tên + 1.946 họ): 3.632 tên dính phiên
/// âm từ 0 % lên 7,5 % ra đúng hai từ; tên một từ chưa có trong từ điển bị tách nhầm 1,3 % (卡特赖特 Cartwright ⇒ "Carter
/// Wright"). Tách theo từ điển như bộ lọc (hai nửa cùng là tên Latin) bắt 34 % nhưng tách nhầm 27 % ⇒ anh chọn cách này.
///
/// **Chỉ nút [Anh]** (`LocalNameFilterPhonetic.english`) dùng — bộ lọc name vẫn tách theo từ điển ("phủ trọn"), anh giữ;
/// đừng gọi từ `LocalNameFilterProperNames`. Dựng một lần mỗi khi từ điển chung đổi
/// (`TranslationDictionaryState.globalSnapshot().revision`) trên task nền, khuôn `VietPhraseMeaningIndex`: chỉ duyệt **khoá**
/// (không giải mã hơn triệu nghĩa), tra nghĩa của vài nghìn khoá đúng dạng. Lớp: Name Chung đã sửa › Name gốc (trừ đã xoá) ›
/// VP Chung đã sửa › VP gốc (trừ đã xoá), khoá gặp ở lớp trước thắng; không dùng từ điển riêng truyện.
struct LocalNameFilterLatinNameRoles: Sendable {
    private struct Role: Sendable {
        let count: Int
        let latin: String
    }

    private let givenNames: [String: Role]
    private let surnames: [String: Role]

    /// "Tên Họ" của cụm dính `text` (một mảnh, không dấu ngăn); `nil` = không có chỗ cắt nào mà nửa trái từng làm tên và
    /// nửa phải từng làm họ.
    func split(_ text: String) -> String? {
        let scalars = Array(text.unicodeScalars)
        guard scalars.count >= 4 else { return nil }
        var best: (score: Int, given: Role, surname: Role)?
        for cut in 2...(scalars.count - 2) {
            guard let given = givenNames[Self.string(scalars[..<cut])],
                  let surname = surnames[Self.string(scalars[cut...])] else { continue }
            let score = min(given.count, surname.count)
            if best.map({ score > $0.score }) ?? true { best = (score, given, surname) }
        }
        guard let best else { return nil }
        return best.given.latin + " " + best.surname.latin
    }

    private static func string(_ scalars: ArraySlice<Unicode.Scalar>) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    // MARK: - Dựng

    private static func build(from global: TranslationDictionaryState.Global) -> LocalNameFilterLatinNameRoles {
        var learner = Learner()
        var seen: Set<String> = []
        let layers: [(dictionary: FrozenTrieDictionary?, deleted: Set<String>)] = [
            (global.customNames, []),
            (global.names, global.deletedNames),
            (global.customVietPhrase, []),
            (global.vietPhrase, global.deletedVietPhrase)
        ]
        for layer in layers {
            guard let dictionary = layer.dictionary else { continue }
            var candidates: [(key: String, separator: Int)] = []
            dictionary.walkEntries(decodeValues: false) { key, _ in
                if let separator = separatorOffset(key) { candidates.append((key, separator)) }
                return true
            }
            for candidate in candidates where !layer.deleted.contains(candidate.key) {
                guard seen.insert(candidate.key).inserted,
                      let match = dictionary.findLongestMatch(text: candidate.key, startIndex: 0),
                      match.length == candidate.key.utf16.count,
                      let latin = twoWordLatin(match.value) else { continue }
                let scalars = Array(candidate.key.unicodeScalars)
                learner.add(string(scalars[..<candidate.separator]), latin: latin.given, to: \.given)
                learner.add(string(scalars[(candidate.separator + 1)...]), latin: latin.surname, to: \.surname)
            }
        }
        return LocalNameFilterLatinNameRoles(givenNames: learner.roles(\.given), surnames: learner.roles(\.surname))
    }

    /// Vị trí (theo code point) của ký tự ngăn khi khoá là chữ Hán + đúng một ký tự không phải chữ Hán + chữ Hán; khác ⇒
    /// `nil`. Chữ Hán = U+4E00–U+9FFF (`[一-鿿]` của bản tham chiếu).
    private static func separatorOffset(_ key: String) -> Int? {
        var offset = 0
        var separator: Int?
        for scalar in key.unicodeScalars {
            if !(0x4E00...0x9FFF).contains(scalar.value) {
                guard separator == nil else { return nil }
                separator = offset
            }
            offset += 1
        }
        guard let separator, separator > 0, separator < offset - 1 else { return nil }
        return separator
    }

    /// Vế nghĩa đầu tiên (tách `/` `|` `¦`) đúng hai từ Latin ASCII viết hoa chữ đầu (`^[A-Z][a-z]+ [A-Z][a-z]+$`).
    private static func twoWordLatin(_ value: String) -> (given: String, surname: String)? {
        for part in value.split(whereSeparator: { $0 == "/" || $0 == "|" || $0 == "¦" }) {
            let words = part.trimmingCharacters(in: .whitespacesAndNewlines)
                .split(separator: " ", omittingEmptySubsequences: false)
            guard words.count == 2, words.allSatisfy(isCapitalizedASCIIWord) else { continue }
            return (String(words[0]), String(words[1]))
        }
        return nil
    }

    private static func isCapitalizedASCIIWord(_ word: Substring) -> Bool {
        let scalars = word.unicodeScalars
        guard scalars.count >= 2, let first = scalars.first, (0x41...0x5A).contains(first.value) else { return false }
        return scalars.dropFirst().allSatisfy { (0x61...0x7A).contains($0.value) }
    }

    /// Bộ đếm lúc dựng: số lần mỗi cụm làm tên / họ và số lần từng từ Latin của nó.
    private struct Learner {
        var given: [String: [String: Int]] = [:]
        var surname: [String: [String: Int]] = [:]

        mutating func add(_ piece: String, latin: String, to table: WritableKeyPath<Learner, [String: [String: Int]]>) {
            self[keyPath: table][piece, default: [:]][latin, default: 0] += 1
        }

        /// Số lần + từ Latin hay gặp nhất (bằng nhau ⇒ từ nhỏ hơn theo thứ tự chữ, để mỗi lần dựng ra như nhau).
        func roles(_ table: KeyPath<Learner, [String: [String: Int]]>) -> [String: Role] {
            self[keyPath: table].compactMapValues { latins in
                guard let top = latins.min(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }) else {
                    return nil
                }
                return Role(count: latins.values.reduce(0, +), latin: top.key)
            }
        }
    }

    // MARK: - Bản nhớ theo revision

    private static let cacheLock = NSLock()
    private static var cached: (revision: UInt64, roles: LocalNameFilterLatinNameRoles)?
    private static var building: (revision: UInt64, task: Task<LocalNameFilterLatinNameRoles, Never>)?

    /// Bảng cho từ điển chung hiện tại: có sẵn ⇒ trả ngay; chưa có ⇒ dựng một lần trên task nền (mọi lượt gọi cùng revision
    /// chờ chung, `await`, không giữ luồng). Từ điển chung vừa đổi (lưu một từ Chung cũng tăng revision) mà đã có bảng cũ ⇒
    /// trả **bảng cũ** ngay, bảng mới dựng ngầm cho lần bấm sau — chỉ lần bấm đầu tiên sau khi mở app phải chờ dựng.
    static func prepared() async -> LocalNameFilterLatinNameRoles {
        let snapshot = TranslationManager.shared.dictionaryState.globalSnapshot()
        let revision = snapshot.revision
        let task: Task<LocalNameFilterLatinNameRoles, Never> = cacheLock.withLock {
            if let cached, cached.revision == revision {
                let ready = cached.roles
                return Task { ready }
            }
            let buildTask: Task<LocalNameFilterLatinNameRoles, Never>
            if let building, building.revision == revision {
                buildTask = building.task
            } else {
                let global = snapshot.global
                buildTask = Task.detached(priority: .userInitiated) { () -> LocalNameFilterLatinNameRoles in
                    let startedAt = CFAbsoluteTimeGetCurrent()
                    let built = Self.build(from: global)
                    Self.cacheLock.withLock {
                        if Self.building?.revision == revision { Self.building = nil }
                        if (Self.cached?.revision ?? 0) < revision || Self.cached == nil { Self.cached = (revision, built) }
                    }
                    let ms = Int((CFAbsoluteTimeGetCurrent() - startedAt) * 1000)
                    AppLogger.shared.log("🔤 [DictEdit] Dựng bảng vai tên / họ Latin: \(built.givenNames.count) tên, "
                        + "\(built.surnames.count) họ, \(ms) ms")
                    return built
                }
                building = (revision, buildTask)
            }
            if let stale = cached?.roles { return Task { stale } }
            return buildTask
        }
        return await task.value
    }
}
