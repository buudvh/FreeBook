---
name: restate
description: Diễn đạt lại yêu cầu của người dùng bằng lời của agent — hiểu là gì, sẽ làm gì, không làm gì, tự giả định gì, còn chỗ nào chưa rõ — rồi DỪNG chờ người dùng duyệt; chỉ bắt tay làm sau khi người dùng xác nhận rõ ràng. Dùng khi người dùng gõ /restate, hoặc nói những câu như "nhắc lại yêu cầu", "diễn giải lại cho anh xem", "hiểu đúng chưa rồi hẵng làm", "xác nhận trước khi làm", "duyệt rồi mới làm", "đừng làm vội", kể cả khi họ muốn áp dụng cho cả phiên. Nhẹ hơn grill-me — một lượt xác nhận, không phỏng vấn nhiều vòng, không viết plan ra file.
---

# restate — diễn đạt lại, chờ duyệt, rồi mới làm

Mục đích: bắt lỗi hiểu sai **trước** khi tốn công sửa code. Đọc lại yêu cầu của chính mình qua lời của agent, người dùng thấy ngay chỗ agent hiểu lệch, chỗ agent tự điền vào, và phạm vi có phình ra không. Một lượt xác nhận rẻ hơn nhiều so với làm xong rồi làm lại.

## Cách gọi

- `/restate <yêu cầu>` — diễn đạt lại phần yêu cầu đi kèm.
- `/restate` không kèm gì — lấy yêu cầu gần nhất của người dùng trong hội thoại. Không có yêu cầu nào để diễn đạt thì hỏi đúng một câu: cần làm gì.
- `/restate cả phiên` (hoặc người dùng nói kiểu "từ giờ cứ diễn giải trước rồi hẵng làm") — bật cho phần còn lại của phiên: mỗi yêu cầu mới **có thay đổi** (sửa file, chạy lệnh làm đổi trạng thái, commit, gửi đi đâu đó) đều qua các bước dưới; câu hỏi thuần hay tra cứu chỉ đọc thì trả lời luôn. Tắt khi người dùng nói "tắt restate" / "khỏi diễn giải nữa".

## Trong lúc chờ duyệt — chỉ đọc

Từ lúc skill chạy tới khi người dùng duyệt: không tạo / sửa / xoá file, không chạy lệnh làm đổi trạng thái (build, cài đặt, git commit / push / checkout…), không mở phiên con hay subagent làm thay. Được đọc (codegraph, Read, Grep, `git log` / `git diff`) để diễn đạt cho đúng.

Lý do: làm trước rồi mới hỏi thì bước duyệt chỉ còn là hình thức — người dùng bảo "không phải vậy" là phải gỡ lại.

## Bước 1 — Tra nhanh cho đủ để nói đúng

Đọc vừa đủ để bản diễn đạt gọi đúng tên thật của thứ sẽ đụng (file, type, màn hình, nhãn tiếng Việt đang hiển thị) thay vì đoán: vài lời gọi `codegraph_explore` hoặc đọc file liên quan, cộng ghi chú phân hệ ở `.claude/rules/` nếu yêu cầu chạm phân hệ đó. Đây chưa phải lúc nghiên cứu sâu hay lên phương án chi tiết — giữ ở mức vài lời gọi.

Điều gì code tự trả lời được thì tự tra, đừng đẩy sang mục "Còn chưa rõ".

## Bước 2 — Viết bản diễn đạt

Viết tiếng Việt, bằng lời của mình — **không chép lại nguyên văn** câu của người dùng, vì chép lại thì người dùng không thấy được agent hiểu thế nào. Ngắn, thường 6–15 dòng. Theo khung dưới, bỏ mục nào trống:

**Mình hiểu là:** 1–3 câu về mục tiêu — người dùng muốn đạt được gì, và vì sao nếu suy ra được.

**Sẽ làm:**
- mỗi dòng một thay đổi cụ thể: ở đâu (file / màn hình / hàm), đổi thành thế nào.

**Không làm:** những thứ sát bên mà mình cố ý để ngoài phạm vi — người dùng muốn thì kéo vào.

**Mình tự giả định:** những chỗ yêu cầu không nói mà mình phải tự điền, ghi rõ từng cái để người dùng sửa. Đây là mục quan trọng nhất: hiểu lệch thường nằm ở đây.

**Còn chưa rõ:** tối đa 3 điểm thật sự cần người dùng quyết (không tra được từ code), mỗi điểm kèm phương án mình đề xuất.

**Xong thì:** người dùng sẽ thấy gì / thế nào là xong; và việc đi kèm theo quy ước repo (entry CHANGELOG, chạy `check_architecture.py`, có commit hay không).

Mẹo:
- Chỗ nào mình hiểu **khác**, **rộng hơn** hay **hẹp hơn** lời người dùng thì nói thẳng ("anh nói X, mình hiểu là cả Y — đúng không?").
- Thay đổi chủ yếu là bố cục giao diện, khó tả đúng bằng chữ ⇒ kèm một mockup inline nhỏ (widget); duyệt bằng mắt nhanh hơn đọc chữ.
- Hơn 3 điểm chưa rõ, hoặc dính quyết định kiến trúc / sản phẩm lớn ⇒ nói ra và đề xuất chuyển sang `/grill-me`, đừng đoán bừa cho đủ khung.

## Bước 3 — Hỏi duyệt rồi dừng

Gọi `AskUserQuestion` **một lần**, gồm:
- câu duyệt: "Mình hiểu như trên đúng chưa?" (header `Duyệt`), hai lựa chọn `Đúng, làm đi` và `Sửa lại` (description: gõ chỗ cần sửa vào ô nhập tự do);
- mỗi điểm "Còn chưa rõ" thành một câu riêng (tối đa 3), lựa chọn mình khuyến nghị đứng đầu, thêm `(Khuyến nghị)` cuối nhãn.

Không có `AskUserQuestion` (agent khác, chế độ không tương tác) ⇒ đánh số các điểm chưa rõ để trả lời ngắn, và kết thúc tin nhắn bằng: "Anh duyệt thì trả lời **ok**, cần sửa chỗ nào thì nói chỗ đó."

Rồi **dừng lượt**. Không làm gì thêm trong lúc chờ.

## Bước 4 — Đọc câu trả lời

- **Duyệt rõ ràng** ("ok", "đúng", "duyệt", "làm đi", chọn `Đúng, làm đi`) ⇒ làm đúng phạm vi đã duyệt, theo quy trình bình thường của repo (`AGENTS.md`, `.agents/AGENTS.md`). Câu trả lời cho các điểm chưa rõ cũng thuộc bản duyệt.
- **Sửa** ⇒ cập nhật bản diễn đạt, chỉ đưa lại phần đã đổi (đánh dấu cái gì khác đi) và hỏi duyệt lại. Chọn `Sửa lại` mà không nói sửa gì thì hỏi: sửa chỗ nào. Chưa làm.
- **Hỏi ngược / trả lời lửng** ("ừ chắc vậy?", "sao lại thế?") ⇒ chưa tính là duyệt: trả lời câu hỏi rồi hỏi duyệt lại.
- **Huỷ** ⇒ dừng, không làm gì.

## Lúc làm và khi xong

- Bản đã duyệt là phạm vi. Đang làm mà thấy phải lệch đáng kể (đụng thêm phân hệ khác, không làm được như đã nói, phải chọn điều người dùng chưa duyệt) ⇒ dừng, nói rõ chỗ lệch và vì sao, xin duyệt phần lệch. Sửa vặt hiển nhiên phục vụ đúng mục tiêu (thiếu import, đổi tên biến cục bộ) thì cứ làm.
- Duyệt bản diễn đạt **không** thay cho các luật xin phép khác: push, xoá dữ liệu, gửi gì ra ngoài vẫn hỏi riêng như thường.
- Báo cáo cuối đối chiếu với bản đã duyệt: đã làm gì, chỗ nào khác bản duyệt và vì sao, gì chưa kiểm chứng.

## Ví dụ (minh hoạ khung, không phải code thật)

Người dùng: "nút tua ở màn nghe cho tua 30s thay vì 15s"

> **Mình hiểu là:** anh muốn mỗi lần bấm nút tua ở màn nghe thì nhảy 30 giây thay vì 15 giây.
>
> **Sẽ làm:**
> - đổi bước tua của nút tua tới và tua lui ở màn nghe từ 15 s thành 30 s, kể cả con số in trên biểu tượng nút.
>
> **Không làm:** bước tua ở màn khoá / nút tai nghe; không thêm tuỳ chọn tự chỉnh bước tua.
>
> **Mình tự giả định:** tua lui cũng đổi thành 30 s cho đối xứng (anh chỉ nói "tua").
>
> **Xong thì:** bấm nút thấy nhảy 30 s; thêm entry CHANGELOG; chưa commit.

Rồi gọi `AskUserQuestion`: "Mình hiểu như trên đúng chưa?" — `Đúng, làm đi` / `Sửa lại`.
