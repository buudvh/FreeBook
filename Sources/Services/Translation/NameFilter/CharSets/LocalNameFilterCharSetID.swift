import Foundation

/// Một **bộ chữ của luật lọc** của Lọc name local (1.3.1167, anh Bửu 2026-11-29: "nếu có rule lọc name dựa vào đuôi, tiền
/// tố hay gì đó có danh sách ký tự thì hãy làm màn quản lý hết cho tôi, màn quản lý đủ xóa, nhập xuất, restore về gốc").
/// Trước bản này các bộ là hằng số viết cứng trong `LocalNameFilterRules`; nay bản gốc nằm ở đây (`defaultEntries`, chép
/// nguyên giá trị đã đo trên Python), người dùng sửa được qua `LocalNameFilterCharSetStore`, bộ lọc đọc bản hiệu lực qua
/// `LocalNameFilterCharTables.current`.
///
/// `rawValue` là khoá lưu trữ + tên mục trong file "Xuất tất cả" — **không đổi**. `pythonName` là hằng tương ứng ở bản tham
/// chiếu `Docs/Plans/local-name-filter-lac/` (`local_name_filter2.py` / `lacpipe.py`; bộ "thêm" ghép với hư từ như Python).
/// Bộ Hậu tố / Tiền tố / Họ / Không phải name (để ghép nghĩa / chặn) có màn riêng từ trước, không nằm ở đây.
enum LocalNameFilterCharSetID: String, CaseIterable, Sendable, Identifiable {
    // MARK: Đuôi
    case detectionSuffixes
    case weakSuffix
    case lacWeakSuffixExtra
    case familySuffix
    case kinshipTitle
    case namePartTail
    case kinTail
    case creature
    case creatureKeepStart
    case commonKeepEnd
    case glueKeepTail
    case tailWords
    case sectGeneric
    // MARK: Chữ đầu name
    case prepHead
    case quantityHead
    case countNumeral
    case countClassifier
    case rankNumeral
    case rankUnit
    case demoLeft
    case placeBadStartExtra
    case numerals
    case commonKeepStart
    case gluePrefix
    // MARK: Chữ trong / cạnh name
    case functionChars
    case lacFunctionChars
    case functionNameOK
    case givenBad
    case placeInnerBad
    case glueKeepBad
    case locativeBefore
    case rightLightExtra
    case headLight
    case trailLight
    case personAfter

    var id: String { rawValue }

    /// Nhóm ở trang "Bộ chữ của luật".
    enum Group: String, CaseIterable, Sendable {
        case suffix
        case head
        case inner

        var title: String {
            switch self {
            case .suffix: return "Đuôi"
            case .head: return "Chữ đầu name"
            case .inner: return "Chữ trong / cạnh name"
            }
        }

        var members: [LocalNameFilterCharSetID] { LocalNameFilterCharSetID.allCases.filter { $0.group == self } }
    }

    /// Dạng một mục.
    enum Unit: Equatable, Sendable {
        /// Đúng một chữ Hán.
        case character
        /// Một cụm 1…`maxLength` chữ Hán.
        case word(maxLength: Int)
        /// Đuôi dò: cụm 1–6 chữ Hán + loại (`chữ|loại`, loại = `rawValue` của `LocalNameFilter.SuffixKind`).
        case detectionSuffix
    }

    var group: Group {
        switch self {
        case .detectionSuffixes, .weakSuffix, .lacWeakSuffixExtra, .familySuffix, .kinshipTitle, .namePartTail, .kinTail,
             .creature, .creatureKeepStart, .commonKeepEnd, .glueKeepTail, .tailWords, .sectGeneric:
            return .suffix
        case .prepHead, .quantityHead, .countNumeral, .countClassifier, .rankNumeral, .rankUnit, .demoLeft,
             .placeBadStartExtra, .numerals, .commonKeepStart, .gluePrefix:
            return .head
        case .functionChars, .lacFunctionChars, .functionNameOK, .givenBad, .placeInnerBad, .glueKeepBad, .locativeBefore,
             .rightLightExtra, .headLight, .trailLight, .personAfter:
            return .inner
        }
    }

    var unit: Unit {
        switch self {
        case .detectionSuffixes: return .detectionSuffix
        case .quantityHead, .tailWords, .sectGeneric: return .word(maxLength: 4)
        // Bộ luật chỉ tra lời 1–2 chữ (`CharClass.personAfterSingle` + `personAfterPairs`).
        case .personAfter: return .word(maxLength: 2)
        default: return .character
        }
    }

    /// Hằng tương ứng ở bản tham chiếu Python (tên mục khi Python đọc file "Xuất tất cả").
    var pythonName: String {
        switch self {
        case .detectionSuffixes: return "DETECTION_SUFFIXES"
        case .weakSuffix: return "WEAK_SUFFIX_CHARS"
        case .lacWeakSuffixExtra: return "LAC_WEAK_SUFFIX_EXTRA"
        case .familySuffix: return "FAMILY_SUFFIXES"
        case .kinshipTitle: return "KINSHIP_TAILS"
        case .namePartTail: return "NAME_PART_TAILS"
        case .kinTail: return "KIN_TAIL"
        case .creature: return "CREATURE_CHARS"
        case .creatureKeepStart: return "CREATURE_KEEP_START"
        case .commonKeepEnd: return "COMMON_KEEP_END"
        case .glueKeepTail: return "A2_TAIL"
        case .tailWords: return "JIANGHU_TAIL"
        case .sectGeneric: return "SECT_GENERIC"
        case .prepHead: return "PREP_HEAD"
        case .quantityHead: return "QUANT_HEAD"
        case .countNumeral: return "COUNT_NUM"
        case .countClassifier: return "COUNT_CLASSIFIER"
        case .rankNumeral: return "RANK_NUM"
        case .rankUnit: return "RANK_UNIT"
        case .demoLeft: return "DEMO_LEFT"
        case .placeBadStartExtra: return "PLACE_BAD_START_EXTRA"
        case .numerals: return "NUMERALS"
        case .commonKeepStart: return "COMMON_KEEP_START"
        case .gluePrefix: return "GLUE_PREFIX"
        case .functionChars: return "FUNCTION_CHARS"
        case .lacFunctionChars: return "LAC_FUNCTION_CHARS"
        case .functionNameOK: return "FUNCTION_NAME_OK"
        case .givenBad: return "GIVEN_BAD"
        case .placeInnerBad: return "PLACE_INNER_BAD"
        case .glueKeepBad: return "A2_BAD"
        case .locativeBefore: return "LOCATIVE_BEFORE"
        case .rightLightExtra: return "RIGHT_LIGHT_EXTRA"
        case .headLight: return "HEAD_LIGHT"
        case .trailLight: return "TRAIL_LIGHT"
        case .personAfter: return "PERSON_AFTER"
        }
    }

    /// Bản gốc (đúng thứ tự hằng cũ). Đuôi dò lấy từ file gốc `NameFilterSuffixes.txt` (dòng không `|off`) — xem
    /// `LocalNameFilterCharSetStore.defaultEntries(_:)`; ở đây rỗng.
    var builtInEntries: [String] {
        switch unit {
        case .character: return Self.characters(builtInText)
        case .word: return builtInWords
        case .detectionSuffix: return []
        }
    }

    /// Chuỗi chữ gốc của bộ một-chữ (chép nguyên từ `LocalNameFilterRules` trước 1.3.1167 — số chữ ghi ở doc từng bộ).
    private var builtInText: String {
        switch self {
        case .weakSuffix: return "原城堂宫山岭峰崖楼江河海渊湖"
        case .lacWeakSuffixExtra: return "卫泽"
        case .familySuffix: return "家氏族"
        case .kinshipTitle: return "伯兄公叔哥妹姐姑姨婶嫂少弟母父爷老舅"
        case .namePartTail: return "儿"
        case .kinTail: return "伯兄叔哥奶妈妹姐姑姨嫂弟爷爸舅"
        case .creature: return "龙狼熊虎猿豹狮蛟蛇鹰雕鹏蝠蝎蛛鼠狐猴鹿鳄蟾鸦枭鹤凤凰麟兕魈蜥妖魔"
        case .creatureKeepStart: return "阿小"
        case .commonKeepEnd: return "儿子"
        case .glueKeepTail: return "团队营店行"
        case .prepHead:
            return "与也于从众会先再几凭到又及只叫可各同向和因在处太奉将就已并当往很才把拉掠数更曾替最朝某此每沿由给而能自至被要让该诸趁跟还这那都随顺必驻著多"
        case .countNumeral: return "一二三四五六七八九十两几数百千万"
        case .countClassifier: return "尊位名个座所"
        case .rankNumeral: return "一二三四五六七八九十百千万两零"
        case .rankUnit: return "阶级品"
        case .demoLeft: return "这那此某每各一二三四五六七八九十两几数"
        case .placeBadStartExtra: return "上下中人入全内出到前去后回外大小往整来某次比满片离至进里"
        case .numerals: return "一七万三两九二五八六几十千四数百"
        case .commonKeepStart: return "小阿老"
        case .gluePrefix: return "小老阿"
        case .functionChars:
            return "一不与个为么也了于些从他以们会但你便其再却又及只各向吗吧呀呢和哈哦啊嘛在地她它对将就已很得您我或才把敢於是有此每没的着给而能自被要让该说过还这连道那都问"
        case .lacFunctionChars:
            return "不与个为么也了于些从他以们会但你便其再却又及只各向吗吧呀呢和哈哦啊嘛在地她它对将就已很得您我或才把敢於是有此每没的着给而能自被要让该说过还这连那都问"
        case .functionNameOK: return "和连才问有于向能自"
        case .givenBad: return "到前去后尽所时"
        case .placeInnerBad: return "似前后如所时般"
        case .glueKeepBad: return "一二三四五六七八九十两几数百千万第诸众各某此该这那每"
        case .locativeBefore: return "于从入出到去回在往离至进"
        case .rightLightExtra: return "冷叫听喝开怒想摇沉淡点皱看笑轻"
        case .headLight: return "上下中冷前去叫叹后听喝开怒想摇时来沉淡点皱看笑说轻道里问"
        case .trailLight: return "上下中也便前却去又叹后就已时来正笑说道都里问"
        case .detectionSuffixes, .tailWords, .sectGeneric, .quantityHead, .personAfter: return ""
        }
    }

    private var builtInWords: [String] {
        switch self {
        case .quantityHead: return ["许多", "诸多", "众多", "一众", "无数", "各大", "所有", "一些", "这些", "那些", "其他", "其余"]
        case .tailWords: return ["江湖"]
        case .sectGeneric: return ["宗门"]
        case .personAfter:
            return ["说道", "笑道", "问道", "喝道", "怒道", "冷笑", "冷哼", "沉声", "淡淡", "轻声", "点头", "摇头", "皱眉", "开口",
                    "说", "道", "问", "笑", "叹"]
        default: return []
        }
    }

    /// Mỗi chữ (code point) một mục, bỏ trùng, giữ thứ tự.
    static func characters(_ text: String) -> [String] {
        var seen = Set<UInt32>()
        var result: [String] = []
        for scalar in text.unicodeScalars where seen.insert(scalar.value).inserted {
            result.append(String(scalar))
        }
        return result
    }
}
