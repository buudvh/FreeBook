import Foundation

/// Tên + lời giải thích (kèm ví dụ) của từng bộ chữ cho màn "Bộ chữ của luật" (`LocalNameFilterCharSetListView`). Chữ
/// thường, không markdown ngoài `**đậm**` (màn hiện bằng `SectionHelpHeader`).
extension LocalNameFilterCharSetID {
    var title: String {
        switch self {
        case .detectionSuffixes: return "Đuôi dò name"
        case .weakSuffix: return "Đuôi yếu"
        case .lacWeakSuffixExtra: return "Đuôi yếu thêm khi phân loại"
        case .familySuffix: return "Đuôi họ tộc"
        case .kinshipTitle: return "Danh xưng thân tộc 1 chữ"
        case .namePartTail: return "Chữ cuối là phần của tên"
        case .kinTail: return "Đuôi thân tộc giữ tên"
        case .creature: return "Đuôi loài vật, yêu ma"
        case .creatureKeepStart: return "Mở đầu giữ là người (loài vật)"
        case .commonKeepEnd: return "Đuôi giữ là người"
        case .glueKeepTail: return "Đuôi nhận thêm khi giữ tên ghép"
        case .tailWords: return "Đuôi chung chung"
        case .sectGeneric: return "Cụm chung ở đầu hoặc cuối"
        case .prepHead: return "Giới từ đứng trước hậu tố"
        case .quantityHead: return "Lượng từ số đông ở đầu"
        case .countNumeral: return "Chữ số trước lượng từ"
        case .countClassifier: return "Lượng từ sau chữ số"
        case .rankNumeral: return "Chữ số trước cấp bậc"
        case .rankUnit: return "Cấp bậc"
        case .demoLeft: return "Chữ chỉ định, chữ số đứng trước"
        case .placeBadStartExtra: return "Chữ không mở đầu địa danh"
        case .numerals: return "Chữ số đứng trước đuôi"
        case .commonKeepStart: return "Mở đầu giữ là người"
        case .gluePrefix: return "Tiền tố không tính là dính"
        case .functionChars: return "Hư từ (bộ luật)"
        case .lacFunctionChars: return "Hư từ (phía LAC)"
        case .functionNameOK: return "Hư từ được nằm trong tên"
        case .givenBad: return "Chữ không nằm trong tên người"
        case .placeInnerBad: return "Chữ không nằm trước đuôi địa danh"
        case .glueKeepBad: return "Chữ chặn giữ tên ghép"
        case .locativeBefore: return "Chữ chỉ hướng đứng trước địa danh"
        case .rightLightExtra: return "Chữ nhẹ bên phải"
        case .headLight: return "Chữ nhẹ sau tên 2 chữ"
        case .trailLight: return "Chữ nhẹ dính sau thực thể"
        case .personAfter: return "Lời đứng sau tên người"
        }
    }

    /// Đoạn giải thích (đoạn đầu: luật làm gì + ví dụ).
    var help: [String] {
        switch self {
        case .detectionSuffixes:
            return ["Đuôi dùng để **dò** name: chữ Hán + đuôi trong bộ này thành ứng viên địa danh / tổ chức / thuật ngữ / tên người có danh xưng (州城大宗门 nhờ đuôi 宗门). Khác danh sách **Hậu tố** — danh sách đó chỉ để ghép nghĩa.",
                    "Mỗi mục có một loại. Địa danh / tổ chức / thuật ngữ dò được khi dài 1–2 chữ, Nhân danh khi dài 2–6 chữ. Xoá một đuôi ⇒ lần lọc sau không còn ứng viên tạo từ đuôi đó."]
        case .weakSuffix:
            return ["Đuôi địa danh dễ trùng tên người (山, 江, 海…): cụm kết thúc bằng các chữ này cần thêm bằng chứng mới tính là địa danh / tổ chức, và tên người kết thúc bằng chúng vẫn giữ là người (李江)."]
        case .lacWeakSuffixExtra:
            return ["Cộng thêm vào **Đuôi yếu**, chỉ khi phân loại thực thể của model LAC (王精卫, 李泽 vẫn là người)."]
        case .familySuffix:
            return ["Họ + một chữ trong bộ này là **họ tộc** (萧家, 林氏 ⇒ \"Tiêu gia\", \"Lâm thị\")."]
        case .kinshipTitle:
            return ["Danh xưng **1 chữ** chỉ nhận chữ trong bộ này, và phải đứng sau ≥ 3 tên khác nhau trong truyện (林兄 ⇒ \"Lâm huynh\"). Danh xưng 2 chữ trở lên lấy từ danh sách Hậu tố loại Nhân danh."]
        case .namePartTail:
            return ["Chữ có trong danh xưng nhưng thực ra là phần của tên: không tách thành danh xưng (王冬儿 giữ nguyên là tên)."]
        case .kinTail:
            return ["Tên người kết thúc bằng chữ thân tộc này thì luật \"cụm từ thường\" không bỏ (陈伯, 林姐 giữ)."]
        case .creature:
            return ["Cụm kết thúc bằng loài vật / yêu ma được xếp **Thuật ngữ** thay vì tên người (蜃龙, 啸月银狼, 赤炎魔)."]
        case .creatureKeepStart:
            return ["Cụm có đuôi loài vật mà mở đầu bằng chữ này vẫn là **tên người** (小龙, 阿虎)."]
        case .commonKeepEnd:
            return ["Model hay gắn từ thường cho cụm này nhưng có đuôi trong bộ ⇒ vẫn giữ là tên người, không đổi sang Thuật ngữ (小鱼儿, 狗蛋子)."]
        case .glueKeepTail:
            return ["Khi giữ tên dạng \"thực thể + phần sau\" (史莱克监察团), phần sau được kết thúc bằng một chữ đuôi dò 1 chữ **hoặc** một chữ trong bộ này."]
        case .tailWords:
            return ["Cụm từ 3 chữ kết thúc bằng một mục trong bộ là cụm chung, bỏ (武者江湖)."]
        case .sectGeneric:
            return ["Cụm từ 3 chữ mở đầu **hoặc** kết thúc bằng một mục trong bộ là cụm chung, bỏ (宗门藏器阁, 州城大宗门, 麾下宗门). Tông môn thật kết thúc bằng 宗 / 门 / 派."]
        case .prepHead:
            return ["Địa danh / tổ chức / thuật ngữ mà phần trước hậu tố chỉ là **1 chữ** trong bộ này ⇒ bỏ (朝城, 处山脉, 众村, 驻岛). Cũng dùng cho \"giới từ + từ thường\" (朝城门)."]
        case .quantityHead:
            return ["Name từ 3 chữ mở đầu bằng một lượng từ số đông trong bộ ⇒ bỏ (许多大家族, 诸多大宗门, 一众江湖)."]
        case .countNumeral:
            return ["Đi cùng **Lượng từ sau chữ số**: name từ 3 chữ mở đầu bằng chữ số + lượng từ ⇒ bỏ (三尊诡物天尊, 四所学院). Chữ số + 大 ở đầu tổ chức cũng bỏ (七大教会)."]
        case .countClassifier:
            return ["Lượng từ đứng ngay sau chữ số ở đầu name (三**尊**诡物天尊, 四**所**学院) ⇒ bỏ. Xem thêm **Chữ số trước lượng từ**."]
        case .rankNumeral:
            return ["Đi cùng **Cấp bậc**: name mở đầu bằng chữ số + cấp bậc ⇒ bỏ, kể cả name đã có (九阶妖王, 八级定装魂导炮弹)."]
        case .rankUnit:
            return ["Chữ cấp bậc đứng sau chữ số ở đầu name (九**阶**妖王). Xem thêm **Chữ số trước cấp bậc**."]
        case .demoLeft:
            return ["Địa danh / tổ chức mà ≥ 60 % số lần trong truyện đứng ngay sau một chữ trong bộ ⇒ là cụm chung, bỏ (这方天界, 一方大陆)."]
        case .placeBadStartExtra:
            return ["Địa danh / tổ chức của bộ luật không được mở đầu bằng chữ trong bộ này **hoặc** một hư từ (上山城, 大海国 bị loại)."]
        case .numerals:
            return ["Phần trước đuôi địa danh chỉ là một chữ số trong bộ ⇒ không phải tên chỗ (三城, 十峰)."]
        case .commonKeepStart:
            return ["Model hay gắn từ thường cho cụm này nhưng mở đầu bằng chữ trong bộ ⇒ vẫn giữ là tên người (小鱼, 阿福, 老张)."]
        case .gluePrefix:
            return ["Chữ này + một thực thể của model (小炽翎, 老柯) không tính là \"dính chữ\" — giữ name."]
        case .functionChars:
            return ["Hư từ của **bộ luật**: tên người / địa danh có hư từ bên trong bị loại (他说城, 林的). Cũng là gốc của **Chữ không mở đầu địa danh** và **Chữ nhẹ bên phải**."]
        case .lacFunctionChars:
            return ["Hư từ khi xét thực thể của **model LAC**: cụm có hư từ bị bỏ hoặc không được nối thêm (宝剑锋|从)."]
        case .functionNameOK:
            return ["Hư từ được phép nằm trong tên người kiểu \"họ + tên\" 2–3 chữ mở đầu bằng họ đơn (于斯年, 裴问心, 石良才)."]
        case .givenBad:
            return ["Chữ thời gian / hướng / trợ từ không được nằm trong phần tên của tên người (东海时, 印生去, 石塔前 bị loại)."]
        case .placeInnerBad:
            return ["Chữ không được nằm trong phần trước đuôi địa danh (宽阔如岛, 妾身所观 bị loại)."]
        case .glueKeepBad:
            return ["Khi giữ tên dạng \"thực thể + phần sau\", phần sau có chữ trong bộ (chữ số, 第, lượng từ, chỉ định) ⇒ không giữ (东城区第一大帮派, 北大陆诸国)."]
        case .locativeBefore:
            return ["Cụm hay đứng ngay sau các chữ chỉ hướng này (从, 回, 往…) được coi là có bằng chứng là địa danh (从**青石镇**来)."]
        case .rightLightExtra:
            return ["Cùng với hư từ: chữ đứng ngay sau tên mà không làm tên \"dính\" chữ sau (林诚|笑, 苏笙|看)."]
        case .headLight:
            return ["Tên người 2 chữ (sau họ) mà chữ cuối thuộc bộ này ⇒ là tên + chữ nhẹ, bỏ (苏笙笑 ⇒ chỉ 苏笙)."]
        case .trailLight:
            return ["Chữ nhẹ dính sau thực thể của model được bóc đi, tối đa 2 chữ (穆小鱼|道 ⇒ 穆小鱼)."]
        case .personAfter:
            return ["Lời thường đứng ngay sau tên người — là bằng chứng cụm đứng trước là tên (林诚**说道**, 苏笙**笑道**). Chỉ nhận mục 1–2 chữ."]
        }
    }

    /// Danh từ cho số mục ("chữ" / "cụm" / "đuôi").
    var unitNoun: String {
        switch unit {
        case .character: return "chữ"
        case .word: return "cụm"
        case .detectionSuffix: return "đuôi"
        }
    }

    /// Phần đầu tên file xuất (không dấu).
    var fileStem: String { "BoChu_" + pythonName }
}
