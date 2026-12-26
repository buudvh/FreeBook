import SwiftUI

/// **Nguồn nội dung duy nhất** của hướng dẫn viết rule dịch nhanh (1.3.692): mục → các ý, mỗi ý một dòng ngắn,
/// có thể kèm một dòng ví dụ dạng "viết → khớp/ra".
///
/// Hai nơi đọc, không nơi nào viết lại nội dung:
/// - `QuickTranslationRuleGuideView` — trang "Hướng dẫn viết rule" hiện đủ mọi mục.
/// - Các nút "?" (`SectionHelpHeader`) ở màn sửa rule, Cấu hình token rule, Bộ ngoặc, Danh sách họ và token tùy chọn — chỉ lấy những ý gắn
///   `HelpSpot` của đúng chỗ đó qua `helpTexts(for:)`.
///
/// Mỗi ý phải đúng với parser/matcher/compiler hiện tại (đã đối chiếu khi viết): sửa engine mà đổi hành vi thì
/// sửa ở đây. Chuỗi là `String` thường, vẽ bằng `Text(verbatim:)` — nội dung đầy `<n>`, `{0}`, `<[>`, `\(`,
/// đọc như markdown là hỏng. Mã lỗi lấy thẳng từ `QuickTranslationRuleIssue.Code` để không gõ sai.
enum QuickTranslationRuleGuide {
    /// Chỗ có nút "?" lấy vài ý của hướng dẫn.
    enum HelpSpot: Hashable, Sendable {
        case pattern
        case replacement
        case tokenSettings
        case bracketList
        /// Màn Danh sách họ của token `<ho>` (1.3.1062).
        case surnameList
        /// Section / màn Token tùy chọn `<@tên>` (1.3.1063).
        case customTokenList
        /// Màn danh sách từ của một token tùy chọn (1.3.1063).
        case customTokenEntries
    }

    struct Point: Sendable {
        let text: String
        let example: String?
        let spots: Set<HelpSpot>
    }

    struct Topic: Identifiable, Sendable {
        let title: String
        let points: [Point]

        var id: String { title }
    }

    /// Ý của mọi mục gắn `spot`, theo đúng thứ tự trong hướng dẫn — mỗi ý một đoạn của popover, không kèm ví dụ.
    static func helpTexts(for spot: HelpSpot) -> [Text] {
        topics.flatMap(\.points)
            .filter { $0.spots.contains(spot) }
            .map { Text(verbatim: $0.text) }
    }

    private static func p(_ text: String, _ example: String? = nil, help: Set<HelpSpot> = []) -> Point {
        Point(text: text, example: example, spots: help)
    }

    private typealias Code = QuickTranslationRuleIssue.Code

    /// "MÃ (cảnh báo): nguyên nhân" — mức độ lấy từ chính `Code.severity`, không ghi tay.
    private static func issue(_ code: Code, _ text: String) -> Point {
        let level: String
        switch code.severity {
        case .hard: level = ""
        case .disabling: level = " (tạm tắt rule)"
        case .warning: level = " (cảnh báo)"
        }
        return p("\(code.rawValue)\(level): \(text)")
    }

    static let topics: [Topic] = [
        Topic(title: "Dòng rule", points: [
            p("Mỗi dòng một rule: mẫu = bản dịch. Dấu = đầu tiên tách hai vế.",
              "第<n>章 = Chương {0}  →  第12章 ra Chương 12"),
            p("Dòng trống, dòng bắt đầu bằng # hoặc // là ghi chú, bị bỏ qua."),
            p("Rule chạy trên chữ gốc, sau Phồn → Giản và trước khi tách từ."),
            p("Chỉ vùng khớp bị thay, phần còn lại vẫn dịch bằng từ điển như cũ."),
            p("Chữ vừa được rule thay không bị rule khác sửa tiếp."),
        ]),
        Topic(title: "Chữ cố định", points: [
            p("Chữ thường trong mẫu khớp đúng nguyên văn, kể cả dấu câu và khoảng trắng."),
            p("Các ký tự ( ) < \\ có nghĩa riêng; muốn khớp chính nó thì thêm \\ phía trước.",
              "\\(求票\\) =  →  xoá (求票)", help: [.pattern]),
            p("Viết (求票) không có \\ là một nhóm: chỉ khớp 求票, không khớp hai dấu ngoặc.", help: [.pattern]),
            p("| trong nhóm và ? ngay sau token hay nhóm cũng cần \\ để thành chữ thường."),
            p("Ngoặc toàn khổ （） khác ngoặc (); không chắc kiểu ngoặc thì dùng <[> <]>."),
            p("Nên có ít nhất một chữ cố định hoặc token ngoặc; neo dòng không tính.", help: [.pattern]),
            p("Mẫu chỉ có token vẫn chạy nhưng thử ở mọi vị trí: nhiều rule kiểu này làm dịch chậm hơn.",
              "<ho><vp> = {1} {0}  →  báo NO_LITERAL_ANCHOR (cảnh báo), rule vẫn áp"),
            p("Mẫu khớp được chuỗi rỗng thì không chạy: chỉ có neo dòng, hoặc mọi phần đều có ?."),
            p("Nhóm chỉ tính là chữ cố định khi nhánh nào cũng có chữ cố định."),
        ]),
        Topic(title: "Token số và nhãn", points: [
            p("<n> số Hán hoặc 0-9, ra số Ả Rập.", "第<n>章 = Chương {0}  →  第一百二十章 ra Chương 120"),
            p("<n> đọc đúng bậc chồng nhau và bỏ qua cụm không phải số: 万万, 千千, 亿万, 万千, 千百, 兆 đứng riêng, 一一, 万一.",
              "<n>年 = {0} năm  →  一万亿年 ra 1000000000000 năm, 亿万年 giữ nguyên"),
            p("Token đứng đầu mẫu không bắt giữa số Ả Rập (3千, 1.5万); <n>、<n> mượn bậc của số sau.",
              "<n>、<n>年 = {0}, {1} năm  →  三、四千年 ra 3000, 4000 năm"),
            p("<y> đọc từng chữ số (Hán hoặc 0-9), không nhận 十 百 千 万.", "<y>年 = năm {0}  →  二零二五年 ra năm 2025"),
            p("<h> chỉ chữ số Hán 〇 零 一 … 九, không nhận bậc hay 0-9.", "<h>号 = số {0}  →  九号 ra số 9"),
            p("<d> chữ số 0-9, kể cả toàn khổ ０-９.", "<d>楼 = tầng {0}  →  １２楼 ra tầng 12"),
            p("<hn> số Hán kể cả bậc (không nhận 0-9), đọc Hán-Việt.",
              "<hn>重天 = {0} trọng thiên  →  九重天 ra cửu trọng thiên", help: [.tokenSettings]),
            p("<m> cụm bậc tròn 十 百 千 万 亿 (1-4 chữ, bậc tăng dần như 十万, 万亿), ra chữ đơn vị: mươi, trăm, ngàn, vạn, ức…",
              "几<m>年 = mấy {0} năm  →  几百年 ra mấy trăm năm, 数十万年 ra mấy chục vạn năm", help: [.tokenSettings]),
            p("{i} của <m> đứng đầu bản dịch thì <m> nhận cả 二十 两百 và 十 ra mười; không đứng đầu thì chỉ nhận bậc trần 十 百 千 万 十万….",
              "<m>几 = {0} mấy  →  十几 ra mười mấy, 二十几 ra hai mươi mấy", help: [.tokenSettings]),
            p("<a> chữ cái A-Z (cả toàn khổ), giữ nguyên hoa thường; <A> thì hoa chữ đầu, còn lại thường.",
              "<a>级 = cấp {0}  →  SSS级 ra cấp SSS", help: [.tokenSettings]),
            p("<L> một nhãn 章 卷 集 节 節 幕 回 折, ra Chương, Quyển, Tập, Tiết, Màn, Hồi, Chiết.",
              "第<n><L> = {1} {0}  →  第3卷 ra Quyển 3"),
            p("Token mặc định khớp 1-12 ký tự, chỉnh bằng <n:1-4>; <L> và <hv> luôn 1 ký tự, <ho> 1-2 chữ, <m> tự nhận 1-4, <@tên> theo danh sách từ."),
        ]),
        Topic(title: "Token từ điển", points: [
            p("<ne> một cụm có trong Name, ra nghĩa Việt của cụm đó.", "<ne>说 = {0} nói  →  张三说 ra Trương Tam nói"),
            p("<pn> một cụm có trong Đại từ."),
            p("<vp> một cụm có trong VietPhrase."),
            p("<hv> đúng một chữ Hán, ra âm Hán-Việt."),
            p("<w> một cụm có trong Name, Đại từ hoặc VietPhrase; có công tắc riêng."),
            p("<ho> một họ người Trung Quốc trong Danh sách họ: họ đơn (王, 李…) hoặc họ kép (欧阳, 司马…), cả phồn thể; ra âm Hán-Việt viết hoa.",
              "老<ho> = lão {0}  →  老王 ra lão Vương"),
            p("<ho> thử họ kép trước; phần sau của mẫu không khớp thì lùi về họ đơn.",
              "<ho>某 = {0} mỗ  →  司马某 ra Tư Mã mỗ"),
            p("Nhiều họ cũng là chữ hay gặp (王, 白, 有, 和…): mẫu có <ho> nên kèm chữ cố định như 老, 某, 家, 氏, 先生."),
            p("Ghép bằng |: <ne|pn> nhận cụm có trong Name hoặc Đại từ."),
            p("Từ điển chưa nạp thì rule có token đó tạm không chạy."),
        ]),
        Topic(title: "Danh sách họ", points: [
            p("Danh sách gốc có sẵn trong app: Bách gia tính, vài họ hay gặp trong truyện, kèm dạng phồn thể.",
              help: [.surnameList]),
            p("Họ thêm, sửa, xoá hay tắt được lưu riêng, danh sách gốc không bị ghi đè; Khôi phục mặc định ở menu … bỏ hết thay đổi.",
              help: [.surnameList]),
            p("Họ đang tắt vẫn nằm trong danh sách nhưng <ho> không khớp.", help: [.surnameList]),
            p("Mỗi họ 1 hoặc 2 chữ Hán; âm đọc chính là chữ <ho> trả ra, nên viết hoa sẵn.", help: [.surnameList]),
            p("Nhập file dạng 王=Vương, mỗi dòng một họ, dòng sai bị bỏ qua; xuất file bỏ họ đang tắt.", help: [.surnameList]),
            p("Mở ở Cấu hình token rule › Danh sách họ; chỉ có một danh sách chung cho mọi truyện."),
        ]),
        Topic(title: "Token tùy chọn", points: [
            p("<@tên> khớp một từ trong danh sách của token tùy chọn cùng tên, ra nghĩa của từ đó.",
              "穿着<@mau>衣服 = mặc áo {0}  →  穿着红色衣服 ra mặc áo màu đỏ", help: [.pattern, .customTokenList]),
            p("Token do anh tự tạo ở Cấu hình token rule › Token tùy chọn, hoặc nút + ở nhóm Tùy chọn của bảng token.",
              help: [.customTokenList]),
            p("Nhấn giữ một token trong bảng token: mở danh sách của nó (nếu có), bật / tắt, xoá token tùy chọn.",
              help: [.pattern]),
            p("Tên gồm a-z, 0-9, _ và bắt đầu bằng chữ; đặt lúc tạo, không đổi được. Mô tả sửa được.",
              help: [.customTokenList]),
            p("Token tắt, đã xoá hoặc chưa có từ thì chỗ dùng nó không khớp; dòng rule vẫn giữ nguyên trong file.",
              help: [.customTokenList]),
            p("Từ dài thử trước; phần sau của mẫu không khớp thì lùi về từ ngắn hơn: 红色 thắng 红.",
              help: [.customTokenEntries]),
            p("Mỗi từ có chữ gốc (tối đa 12 ký tự) và nghĩa; nghĩa chính là chữ {i} trả ra.", help: [.customTokenEntries]),
            p("Bấm + để thêm nhiều từ một lần, mỗi dòng 红色=màu đỏ; chữ đã có thì nghĩa mới ghi đè, dòng sai bị bỏ qua.",
              help: [.customTokenEntries]),
            p("Nhập / xuất file dạng 红色=màu đỏ, mỗi dòng một từ; dòng sai bị bỏ qua.", help: [.customTokenEntries]),
            p("<@TÊN> viết hoa cả tên thì nghĩa được viết hoa chữ đầu mọi từ, như <VP>."),
            p("Không nhận độ dài :min-max, không ghép |; muốn “hoặc” thì dùng nhóm (<@a>|<@b>)."),
            p("Một bộ chung cho mọi truyện, tối đa 50 token và 20.000 từ."),
        ]),
        Topic(title: "Viết hoa nghĩa", points: [
            p("Viết HOA tên token chữ thì nghĩa của nó được viết hoa chữ đầu mọi từ, như nút AA.",
              "<VP>宗 = {0} Tông  →  天剑宗 ra Thiên Kiếm Tông", help: [.pattern, .replacement]),
            p("Dùng cho <NE> <PN> <VP> <W> <HV> <HN> <M> <A> <HO> và <@TÊN>; vẫn kèm độ dài, ? và |: <VP:1-4>, <NE|PN>?.",
              help: [.pattern]),
            p("Chạm chip token trong mẫu rồi bấm AA hoa nghĩa để đổi qua lại; viết tay cũng được."),
            p("Cả token phải cùng viết hoa hoặc cùng viết thường: <NE|pn> là lỗi."),
            p("Phần còn lại của mỗi từ thành chữ thường: <A> trên SSS ra Sss."),
            p("Token số <n> <y> <h> <d> và <any> không có bản viết hoa; <L> vốn đã ra Chương, Quyển… viết hoa."),
            p("<ho> vốn ra âm họ viết hoa sẵn; <HO> cho cùng kết quả."),
            p("<VP> theo đúng công tắc của <vp>: tắt VietPhrase là tắt cả hai.", help: [.tokenSettings]),
            p("<vp>宗 và <VP>宗 là hai mẫu khác nhau; đổi trên rule đã có thì Lưu sẽ hỏi Thay rule cũ hay Lưu thêm."),
        ]),
        Topic(title: "Cụm bất kỳ", points: [
            p("<any> khớp mọi ký tự, kể cả dấu câu và khoảng trắng, chỉ dừng ở chỗ xuống dòng.",
              help: [.pattern, .tokenSettings]),
            p("Mặc định 1-50 ký tự; chỉnh bằng <any:1-6>, thanh độ dài tới 100.", help: [.tokenSettings]),
            p("Trả nguyên văn, phần chữ Hán vẫn được dịch tiếp bằng từ điển.",
              "<any:1-6>的<any:1-6> = {1} của {0}  →  我的剑 ra kiếm của ta", help: [.tokenSettings]),
            p("Luôn thử cụm dài nhất trước: <any>的 trên A的B的 bắt A的B."),
            p("Muốn cụm ngắn thì giới hạn độ dài, ví dụ <any:1-6>."),
            p("Không bắt đầu hay kết thúc giữa một Name riêng; nuốt trọn Name thì được."),
            p("Rule có <any> phải có chữ cố định hoặc token ngoặc."),
            p("<any> không ghép | với token khác."),
        ]),
        Topic(title: "Ngoặc", points: [
            p("<[> khớp một ngoặc mở, <]> khớp một ngoặc đóng, lấy trong Bộ ngoặc đang bật.",
              help: [.pattern, .tokenSettings, .bracketList]),
            p("Bộ ngoặc chung ở Cấu hình token rule; từng truyện đặt riêng ở Cài đặt đọc.", help: [.bracketList]),
            p("Mở và đóng phải cùng cặp, đoạn giữa phải cân bằng.",
              "<[><any><]>  →  (a)Y(b) khớp (a) rồi (b); 【a) không khớp", help: [.bracketList]),
            p("Không sinh {i}: thêm ngoặc không làm đổi số của token khác.", help: [.bracketList]),
            p("Ký tự ngoặc nằm trong vùng khớp nên bị thay; muốn giữ thì viết ngoặc vào bản dịch.",
              help: [.bracketList]),
            p("<]> không đi cặp với <[> nào thì nhận mọi ngoặc đóng."),
            p("Thêm ? để ngoặc có thể vắng; ngoặc không nhận | hay độ dài."),
            p("Ngoặc tính như chữ cố định: mẫu không có chữ thường nhưng có ngoặc không bị cảnh báo NO_LITERAL_ANCHOR.",
              "<[><any><]><END> =  →  xoá cụm ngoặc cuối dòng", help: [.bracketList]),
            p("Bỏ cụm ngoặc cuối tên chương; rule có vài cảnh báo nhưng vẫn chạy.",
              "<START>第<n><L><any><[><any><]><END> = Chương {0}: {2}  →  第48章 修行路上没有如果(求银票) ra Chương 48: …"),
        ]),
        Topic(title: "Neo dòng", points: [
            p("<START> là đầu dòng, <END> là cuối dòng: không nuốt ký tự, không sinh {i}.",
              help: [.pattern, .tokenSettings]),
            p("Bỏ qua khoảng trắng thụt đầu hay thừa cuối dòng; khoảng trắng đó giữ nguyên.",
              "<START>第<n>章 = Chương {0}  →  khớp 　　第12章, không khớp 他说第12章", help: [.tokenSettings]),
            p("Dòng là chuỗi đem dịch: một đoạn khi đọc, cả tên chương, hoặc từng dòng khi xuất TXT."),
            p("Neo không tính là chữ cố định: <START><n> báo NO_LITERAL_ANCHOR nhưng vẫn chạy; <START> đứng một mình không chạy."),
            p("Neo không nhận ?, | hay độ dài."),
            p("Cách viết cũ <^> và <$> vẫn chạy như <START> và <END>."),
        ]),
        Topic(title: "Nhóm", points: [
            p("(a|b) khớp một trong các nhánh, thử theo thứ tự viết."),
            p("? sau token hoặc nhóm: có thể vắng, khi đó {i} của nó rỗng.",
              "第<n>章(上|下)? = Chương {0}  →  khớp cả 第3章 lẫn 第3章上", help: [.pattern]),
            p("? sau chữ thường chỉ là dấu ? bình thường; | ngoài nhóm cũng là chữ thường."),
            p("Nhóm không được đánh số; token trong nhóm vẫn có {i}."),
            p("Các nhánh của một nhóm dùng chung số {i}; sau nhóm đếm tiếp từ nhánh nhiều token nhất.",
              "(（<any>）|【<any>】) = [{0}]  →  chỉ sinh một {0}", help: [.pattern]),
        ]),
        Topic(title: "Bản dịch", points: [
            p("{0}, {1}… là token theo thứ tự viết; neo, ngoặc và nhóm không được đánh số.", help: [.replacement]),
            p("Token không có trong bản dịch vẫn khớp và bị thay, chỉ là cảnh báo.",
              "第<n><L> = Chương {0}  →  <L> nuốt chữ 章 mà không xuất ra", help: [.replacement]),
            p("{i} lớn hơn số token là lỗi, rule không chạy.", help: [.replacement]),
            p("Bản dịch để trống thì xoá vùng khớp.", "\\(求票\\) =  →  xoá (求票)", help: [.replacement]),
            p("Khoảng trắng thừa được gộp: Chương {0}: {2} vẫn ra một dấu cách dù {2} có dấu cách đầu.",
              help: [.replacement]),
            p("Muốn giữ ngoặc thì viết vào bản dịch.", "<[><any><]> = ({0})  →  【求票】 ra (求票) rồi dịch tiếp"),
        ]),
        Topic(title: "Bộ rule và ưu tiên", points: [
            p("Ba bộ: riêng của truyện, tên chương (chỉ khi dịch tên chương), chung."),
            p("Hai rule chồng nhau thì rule bắt đầu khớp sớm hơn trong câu luôn thắng."),
            p("Cùng vị trí thì so theo Thứ tự ưu tiên rule (chỉnh được): chữ ghim, số chữ khớp, hạn mức token, bộ rule."),
            p("Mặc định nhiều chữ ghim hơn thắng, rồi khớp dài hơn, hạn mức nhỏ hơn, rồi riêng > tên chương > chung."),
            p("Hoà mọi tiêu chí thì token ký tự hẹp hơn thắng (<d> thắng <n>), cuối cùng là dòng viết trước."),
            p("Tên chương đã có bản dịch lưu trong mục lục chỉ đổi sau khi bấm “Dịch lại tên chương”."),
            p("Tắt token ở Cấu hình token rule là tạm bỏ mọi rule có token đó; file rule không bị sửa.",
              help: [.tokenSettings]),
            p("Từng truyện đặt riêng được thứ tự ưu tiên, công tắc token và bộ ngoặc ở Cài đặt đọc.",
              help: [.tokenSettings]),
        ]),
        Topic(title: "Lỗi hay gặp", points: [
            issue(.anyWithoutLiteral, "rule có <any> mà không có chữ cố định hay token ngoặc; thêm chữ cố định."),
            issue(.noLiteralAnchor, "mẫu chỉ có token (neo không tính); rule vẫn chạy nhưng thử ở mọi vị trí, nên thêm chữ cố định nếu được."),
            issue(.zeroWidthPattern, "mẫu khớp được chuỗi rỗng (chỉ có neo, hoặc mọi phần đều có ?); thêm một token hay chữ bắt buộc."),
            issue(.unbalancedParens, "thiếu ( ) hoặc >; muốn khớp ngoặc thật thì viết \\( \\)."),
            issue(.unknownTokenName, "sai tên token (phân biệt hoa thường: <N>, <start>, <Vp>), trộn hoa thường <NE|pn> hoặc viết sai: <START>?, <[|n>, <n:0-3>."),
            issue(.invalidRefIndex, "{i} lớn hơn số token; đếm lại, neo, ngoặc và nhóm không có số."),
            issue(.unusedCapture, "token không xuất ra bản dịch; rule vẫn chạy."),
            issue(.duplicatePattern, "trùng mẫu trong cùng bộ; dòng viết trước thắng."),
            issue(.multipleConsecutiveWildcards, "hai token dán nhau như <n><L>; vẫn chạy nhưng dễ chia sai."),
            issue(.literalSpaceInPattern, "mẫu có dấu cách; chữ Trung hầu như không có."),
            issue(.weakAnchor, "chữ cố định chỉ gồm chữ quá phổ biến (的, 了, 是…), dễ khớp bừa."),
            issue(.dictTokenWithoutDictionary, "từ điển của token chưa nạp, hoặc token tùy chọn chưa có / đang tắt / chưa có từ."),
            issue(.ruleTooComplex, "rule thử quá nhiều cách chia nên bị dừng; thu hẹp độ dài token."),
            issue(.unparseableRuleLine, "dòng không có dạng mẫu = bản dịch."),
            issue(.emptyPattern, "vế trái dấu = để trống."),
        ]),
    ]
}
