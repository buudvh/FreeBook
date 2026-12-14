import Foundation

/// **Chữ phiên âm kana / tên ngoại** cho nút [Nhật] (1.3.1306, `LocalNameFilterJapaneseGuess`; anh Bửu: "Đoán nghĩa nhật còn
/// nhiều từ đoán ko đúng ko đc"): truyện Trung viết tên katakana bằng chữ đọc theo âm (卡卡西 Kakashi, 阿斯玛 Asuma, 雷姆
/// Remu), mà bảng `chars` của bảng tên Nhật chỉ có cách đọc kiểu Nhật của chữ trong tên Nhật (học từ mecab-ipadic) ⇒ chữ như
/// 卡 玛 娜 斯 không có cách đọc ⇒ trước đây "không phiên được". Bảng tay, mỗi chữ một âm tiết Hepburn (bản chép
/// `KANA_GROUPS` của `Tools/lac-export/jp_phonetic_button.py`); chỉ dùng khi đoán theo chữ Hán hỏng.
enum LocalNameFilterJapaneseKanaChars {
    typealias Word = LocalNameFilterWord

    /// Ghép âm tiết của mọi chữ rồi viết hoa chữ đầu (`str.capitalize()`); chữ nào không có trong bảng ⇒ `nil`.
    static func reading(of word: Word) -> String? {
        var joined = ""
        for scalar in word.scalars {
            guard let syllable = syllables[scalar] else { return nil }
            joined += syllable
        }
        guard let first = joined.first else { return nil }
        return String(first).uppercased() + joined.dropFirst().lowercased()
    }

    static let syllables: [UInt32: String] = {
        var map: [UInt32: String] = [:]
        for (syllable, chars) in groups {
            for scalar in chars.unicodeScalars {
                map[scalar.value] = syllable
            }
        }
        return map
    }()

    /// Âm tiết ⇒ các chữ đọc như vậy (một chữ chỉ ở một nhóm).
    private static let groups: [(String, String)] = [
        ("a", "阿亚啊"), ("i", "伊"), ("u", "乌"), ("e", "艾埃耶"), ("o", "奥欧"), ("ai", "爱"), ("an", "安"), ("in", "因"),
        ("ka", "卡咖嘉佳"), ("ki", "基琪其"), ("ku", "库酷克"), ("ke", "肯"), ("ko", "科柯寇"), ("kai", "凯"),
        ("ga", "嘎伽"), ("gi", "吉"), ("gu", "格古"), ("go", "戈哥"),
        ("sa", "萨沙莎撒"), ("shi", "西诗史"), ("su", "斯丝苏"), ("se", "塞瑟"), ("so", "索"), ("sai", "赛"), ("san", "桑"),
        ("za", "扎札"), ("ji", "济"), ("zu", "兹祖"), ("ze", "泽"),
        ("ta", "塔"), ("chi", "契蒂"), ("tsu", "茨"), ("te", "帖"), ("to", "托特"), ("tai", "泰"), ("ton", "顿"),
        ("da", "达妲"), ("de", "迪"), ("do", "多朵德"), ("dai", "戴黛"), ("dan", "丹"),
        ("na", "纳娜那奈"), ("ni", "尼妮"), ("nu", "努奴"), ("ne", "内涅"), ("no", "诺"),
        ("ha", "哈"), ("hi", "希"), ("fu", "夫弗芙"), ("fi", "菲"), ("he", "赫"), ("ho", "霍"),
        ("ba", "巴芭吧"), ("bi", "比碧毕维薇"), ("bu", "布卜"), ("be", "贝"), ("bo", "波博"),
        ("pa", "帕派"), ("pi", "皮匹"), ("pu", "普"), ("pe", "佩"), ("po", "坡珀"),
        ("ma", "玛马"), ("mi", "米咪蜜"), ("mu", "姆穆"), ("me", "梅"), ("mo", "莫摩"), ("man", "曼"), ("mon", "蒙门"),
        ("ya", "雅娅"), ("yu", "尤优"), ("yo", "约"),
        ("ra", "拉菈啦"), ("ri", "里莉丽利"), ("ru", "鲁露卢璐尔"), ("re", "雷蕾勒列"), ("ro", "罗洛萝"), ("rin", "琳"),
        ("ran", "兰"),
        ("wa", "瓦娃哇"), ("wo", "沃"), ("n", "恩"),
        ("sha", "夏"), ("shu", "修"), ("sho", "肖"), ("cha", "查恰"), ("jo", "乔"), ("ryu", "琉"), ("kyu", "丘"),
    ]
}
