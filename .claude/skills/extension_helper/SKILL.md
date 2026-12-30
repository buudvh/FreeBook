---
name: extension_helper
description: Viết, sửa, gỡ lỗi tiện ích JavaScript của Tàng Công Các (plugin.json, home, genre, search, detail, toc, chap, track, explore, tts, translate, forum, news, name, tool) và sửa môi trường chạy JS trong app iOS. Dùng khi làm tiện ích cho một trang, tiện ích lỗi / ra rỗng, hoặc thêm API cho tiện ích.
---

# Tiện ích JavaScript của Tàng Công Các

Nội dung dưới đây đối chiếu với source engine ở bản app 1.3.1441. **Source thắng skill**: thấy lệch thì tin source rồi sửa skill. Skill có hai bản giống hệt nhau (`.agents/skills/extension_helper/` và `.claude/skills/extension_helper/`), sửa thì sửa cả hai.

Chỗ tra trong source:

| Cần biết | Đọc |
|---|---|
| Script nhận / trả gì | `Sources/Services/Extensions/Manager/ExtensionManager*.swift` và các mapper cùng thư mục |
| API JS mà script gọi được | `Sources/Services/Extensions/Engine/Bootstrap/*.swift` (JS nguyên văn), `Engine/JSExecutor*.swift` (phần native) |
| `Html`, `select`… | `JSDom.swift` |
| Video | `Sources/Services/Video/VideoSourceResolver.swift` |
| Bẫy đã chốt | `.claude/rules/extensions-js.md`, `comic-video.md`, `audio-playlist.md`, `tts.md` |

Tiện ích thật để làm mẫu: `buudvh/leech_story_ext` (`69shuba` truyện chữ Trung, `voz` diễn đàn, `vnexpress` tin tức, `stv.name` name, `g.tts` giọng đọc) và `damhoangbuu98/tangcongcac_ext` (`animehay` video, `zingmp3` âm thanh, `chatgptweb` dịch).

## Cách làm

1. Lấy HTML / JSON thật của trang trước khi viết selector. UA mặc định của `fetch` là Safari iPhone, nên trang trả về là bản di động.
2. Chọn tiện ích thật gần nhất làm mẫu.
3. Viết theo thứ tự `detail`, `toc`, `chap`, rồi `search`, `home`, `genre`.
4. Tăng `version`, đóng lại zip, sửa registry của kho (mục "Kho").
5. Kiểm trên app: ngăn kéo `…` của màn tiện ích › **Kiểm tra tiện ích**. Không có máy thì nói rõ là chưa chạy thử.

## 1. Gói tiện ích

`plugin.json` và `icon.png` (144×144) ở gốc; script ở gốc hoặc `src/` (tìm gốc trước). Chữ phải là UTF-8. Lúc cài, app chỉ giữ `plugin.json`, file `.js` và icon.

```json
{
  "metadata": {
    "name": "My Source",
    "author": "Author",
    "version": 1,
    "source": "https://mysource.com",
    "regexp": "(https?://)?(www\\.|m\\.)?mysource\\.com/(book|truyen)/[^/?#]+/?",
    "description": "Mô tả ngắn",
    "locale": "vi_VN",
    "type": "novel"
  },
  "script": {
    "home": "home.js",
    "genre": "genre.js",
    "search": "search.js",
    "detail": "detail.js",
    "toc": "toc.js",
    "chap": "chap.js"
  },
  "config": {
    "BASE_URL": { "title": "Địa chỉ trang", "mode": "input", "format": "text", "default": "https://mysource.com" },
    "SORT": { "title": "Sắp xếp", "mode": "select", "format": "single", "values": ["update", "view"], "default": "update" },
    "SHOW_VIP": { "title": "Hiện chương VIP", "mode": "toggle", "format": "boolean", "default": "false" }
  }
}
```

- `version`: số nguyên, phải tăng thì app mới báo có bản mới.
- `source`: gốc để ghép link tương đối và để đồng bộ cookie đăng nhập.
- `regexp`: nhận link **truyện** dán vào. Nút nhập link khớp một phần, không phân biệt hoa thường; tự gắn lại nguồn khớp **trọn** link, thử cả link bỏ `http(s)://` và `/` cuối. Vì vậy để `(https?://)?` và `/?` là tuỳ chọn, đừng ép `^https://…$`.
- Nội dung nhạy cảm: `"nsfw": true` (kiểu cũ `"tag": "nsfw"` vẫn nhận).
- `packageId` suy từ `name` (chữ thường, dấu cách thành `_`), nên đổi tên là thành tiện ích khác. Tên không được có `/`.

### Loại (`type`) và script cần có

| `type` | Script |
|---|---|
| `novel`, `chinese_novel` | `detail`, `toc`, `chap`; tuỳ chọn `search`, `home`, `genre`, `page`, `explore` |
| `comic` | như truyện chữ, `chap` trả ảnh |
| `video` | như trên và **bắt buộc** `track` |
| `audio` (hoặc `music`) | như trên và **bắt buộc** `track` |
| `forum` / `news` | `home` / `genre` / `search` và `posts` / `article` |
| `tts` | `voice`, `tts` |
| `translate` | `language`, `translate`; tuỳ chọn `model`, `style` |
| `name` | `name`; tuỳ chọn `search` (riêng của Tàng Công Các) |
| `tool` | công cụ cho Trợ lý AI, khai ở `tools` thay cho `script` (mục "Công cụ cho Trợ lý AI") |

Thiếu `type` thì app coi là truyện chữ.

### `config`

Mỗi khoá thành **biến toàn cục, luôn là chuỗi**: so `SHOW_VIP === "true"`, `parseInt(LIMIT, 10)`. Muốn có giá trị dự phòng thì `localConfig.getItem("BASE_URL", "https://…")`. `mode`: `input`, `select`, `list`, `toggle`. Mục `select` / `list` / `toggle` mà script của tab (hoặc file nó `load`) nhắc tới sẽ hiện trong nút Bộ lọc của tab đó.

Khoá trần app tự hiểu, ghi thẳng giá trị: `thread_num`, `delay`, `support_url` (nút mở trang đăng nhập), `preload_size`, `max_length`, `required_api_key`.

### Kho

`plugin.json` ở gốc kho: `{ "metadata": { "name", "author", "description" }, "data": [ { "name", "author", "path", "version", "source", "icon", "description", "type", "locale", "nsfw" } ] }`. `name` và `path` (URL raw của zip) bắt buộc. Mỗi lần sửa tiện ích: tăng `version` ở **cả hai** `plugin.json`, đóng lại zip (`plugin.json` nằm ở gốc zip hoặc sâu một thư mục).

## 2. Luật chung của script

- Mỗi file có hàm toàn cục `execute(...)`, trả `Response.success(data)`, `Response.success(data, next)` hoặc `Response.error("lý do")`.
- **Lỗi thì trả `Response.error` có lý do** (`"HTTP " + res.status`). Đừng `return null`, `""` hay `Response.success([])` khi tải hỏng: người dùng chỉ thấy "không trả về dữ liệu" hoặc danh sách rỗng, không biết vì sao. Exception không bắt được app tự đổi thành lỗi kèm số dòng.
- Mỗi lần gọi chạy trong môi trường mới, biến toàn cục không giữ lại. Cần giữ thì dùng `localStorage` (lâu dài) hoặc `cacheStorage` (RAM). Vài đường lại dùng chung môi trường nhiều lượt (tải chương, script ảnh, dịch, TTS), nên cũng đừng dựa vào biến toàn cục còn sạch.
- `load('libs.js')` để dùng chung code: viết ở **cột 0, đầu file**. File được nạp chạy trước, khai báo trùng tên thì script chính thắng. Thiếu file là im lặng bỏ qua. `load('crypto.js')` có sẵn CryptoJS nếu tiện ích không tự kèm.
- `link` / `url` trả ra là **danh tính** của truyện và chương: giữ ổn định, không nhét token hay thời gian. Link tương đối được ghép với `host` của mục, thiếu thì `source`. Tránh link có `http://` lần thứ hai bên trong (`…?u=https://…`): app giữ phần sau cùng.
- Script chạy đồng bộ; `fetch` trả thẳng kết quả, không cần `await`.

## 3. Script danh sách

### `home.js`, `genre.js`: khai tab

```javascript
function execute() {
    return Response.success([
        { title: "Mới cập nhật", input: "/danh-sach/moi-cap-nhat?page={0}", script: "gen.js" },
        { title: "Tiên hiệp", input: "/the-loai/tien-hiep", script: "gen.js" }
    ]);
}
```

`input` là chuỗi đưa cho `script`. **Thiếu `script` thì app chạy `search.js`**, nên `input` là đường dẫn thì phải có script danh sách riêng (tên tuỳ ý, vd `gen.js`). Thiếu `title`, hoặc thiếu cả `input` lẫn `link`, thì mục bị bỏ.

### `gen.js` (mẫu): danh sách của một tab

Cùng mẫu cho `genres` / `suggests` của `detail`. Chữ ký `execute(input, page)`; **trang đầu `page` là `""`**. `{0}` trong `input` được app thay bằng số trang.

```javascript
function execute(input, page) {
    page = page || "1";
    var url = BASE_URL + input + (input.indexOf("?") < 0 ? "?" : "&") + "page=" + page;
    var res = fetch(url);
    if (!res.ok) return Response.error("HTTP " + res.status + " " + url);
    var doc = res.html();
    var data = [];
    doc.select(".book-item").forEach(function (e) {
        var a = e.select("h3 a").first();
        data.push({
            name: a.text(),
            link: a.attr("href"),
            cover: e.select("img").first().attr("data-src"),
            description: e.select(".author").text(),
            host: BASE_URL
        });
    });
    var next = doc.select(".pagination .next").size() > 0 ? String(parseInt(page, 10) + 1) : null;
    return Response.success(data, next);
}
```

(Mẫu này tự gắn `page`, nên đi với `input` không có `{0}`; dùng `{0}` thì bỏ phần gắn `page`.)

**Trang kế nằm ở tham số thứ hai của `Response.success`.** Thiếu nó (và `input` không có `{0}`) thì danh sách dừng ở trang đầu. `next` là chuỗi mờ, app truyền lại nguyên văn làm `page`, nên có thể là số trang, cursor hay URL. Danh sách của tab chỉ tải tiếp khi trang vừa rồi có từ 10 mục trở lên; tìm kiếm và diễn đàn / tin tức dừng khi trang không thêm mục mới. Mục trùng link bị lọc.

### `search.js`

```javascript
function execute(keyword, page) {
    page = page || "1";
    var res = fetch(BASE_URL + "/search?q=" + encodeURIComponent(keyword) + "&page=" + page);
    if (!res.ok) return Response.error("HTTP " + res.status);
    // … dựng data như gen.js
    var data = [], next = null;
    return Response.success(data, next);
}
```

Từ khoá tới **chưa mã hoá URL**, tự `encodeURIComponent`. Trang đầu `page` là `"1"`.

Mục: `{ name, link, host, cover, author, description, tag, type }`. Không có `link` thì kết quả tìm bị bỏ. `type: "forum"` / `"news"` mở thẳng màn đọc bài; `type: "short"` trong tiện ích video mở luồng video dọc.

### `explore.js` (tuỳ chọn)

`execute()` trả mảng khối `{ id, title, subtitle, type, shape, items, more }`, hoặc `script` + `input` thay `items` để tải riêng.
- `type`: `banner`, `horizontal_list`, `grid`, `list`, `ranking`, `chip`, `news_hero`, `news_list`, `board_list`, `thread_list`. `shape`: `book`, `square`, `circle`, `movie`, `short`.
- Mục: `{ name, cover, link, description, tag, host, type, action }`; `action` / `more`: `{ type: "list" | "detail" | "explore", name, script, input }`.

## 4. Chi tiết, mục lục, chương

### `detail.js`

```javascript
function execute(url) {
    var res = fetch(url);
    if (!res.ok) return Response.error("HTTP " + res.status);
    var doc = res.html();
    var info = [
        "Trạng thái: " + doc.select(".status").text(),
        "Mới nhất: " + doc.select(".latest a").first().text()
    ];
    var genres = [];
    doc.select(".genres a").forEach(function (a) {
        genres.push({ title: a.text(), input: a.attr("href"), script: "gen.js" });
    });
    return Response.success({
        name: doc.select("h1.title").text(),
        author: doc.select(".author").text(),
        cover: doc.select(".cover img").first().attr("src"),
        description: doc.select(".intro").html(),
        detail: info.join("<br>"),
        host: BASE_URL,
        genres: genres
    });
}
```

`detail` là **thông tin thêm** (trạng thái, số chữ, chương mới…), hiện dưới phần giới thiệu. Không phải URL. `description` và `detail` nhận HTML, xuống dòng bằng `<br>`.

Tuỳ chọn: `suggests` và `genres` (`[{ title, input, script }]`, script mặc định `search.js`), `comments` (cùng dạng, mặc định `comment.js`). Script bình luận: `execute(input, page)` trả `[{ name, content, description, avatar, replies, reply_source: { input, script }, reply_count }]` kèm `next`. Với tiện ích video, `type: "video"` + `format: "short"` là phim ngắn nhiều tập.

### `page.js` (tuỳ chọn) và `toc.js`

`page.js`: `execute(url)` trả mảng chuỗi URL, mỗi chuỗi được đưa nguyên văn vào `toc.js`. Dùng khi mục lục chia nhiều trang. Không có `page` thì `toc` nhận link truyện.

Mục `toc`: `{ name, url, host, description, type, lock, pay }`. `lock: true` là chương đang khoá, `pay: true` là chương trả phí; app tự vẽ icon khoá ở hàng chương nên đừng ghép 🔒 / 🔑 vào `name`. Đã mua thì trả `lock: false, pay: true`; chỉ có `pay` mà thiếu `lock` thì app coi là khoá.

```javascript
function execute(url) {
    var res = fetch(url);
    if (!res.ok) return Response.error("HTTP " + res.status);
    var data = [];
    res.html().select(".chapter-list a").forEach(function (a) {
        data.push({ name: a.text(), url: a.attr("href"), host: BASE_URL });
    });
    if (data.length === 0) return Response.error("Không thấy chương nào ở " + url);
    return Response.success(data);
}
```

Nhận `url` hoặc `link`. Thứ tự phải từ **chương cũ tới mới**; trang liệt kê ngược thì `data.reverse()`. Mục lục rỗng là lỗi (chỉ trang cuối của mục lục nhiều trang được rỗng). Tiện ích truyện tranh, video, âm thanh có thể chèn `{ name, type: "section" }` làm tiêu đề nhóm.

### `chap.js` truyện chữ

**Trả `.html()`, đừng trả `.text()`**: `.text()` dồn cả chương thành một đoạn, hỏng cả màn đọc lẫn nghe.

```javascript
function execute(url) {
    var res = fetch(url);                       // trang GBK giải sai thì res.html("gbk")
    if (!res.ok) return Response.error("HTTP " + res.status);
    var content = res.html().select("#content");
    if (content.size() === 0) return Response.error("Không thấy nội dung chương");
    content.select("script, style, h1, .ads").remove();
    return Response.success(content.html());
}
```

App chỉ đổi `<br>`, `<p>`, `<div>` (và thẻ đóng của chúng) thành xuống dòng, bỏ mọi thẻ khác rồi tách đoạn theo dòng. Trang ngắt đoạn bằng thẻ khác (`<li>`, `<h2>`, `<span>` dạng khối…) thì tự chèn `<br>`. App không bỏ ruột `<script>` / `<style>`, nên tự `remove()`. Trả chữ có `\n` hoặc mảng chuỗi (app nối bằng `\n`) cũng được. Nội dung rỗng là lỗi.

## 5. Truyện tranh, video, âm thanh

### `chap.js` truyện tranh

Mảng URL ảnh, hoặc `{ link, fallback, script, width, height, referer, headers }` (`fallback`: một URL hoặc mảng).

Ảnh bị mã hoá / xáo thì khai `script`; script đó nhận `execute(link)` và trả ảnh dạng base64 (base64 trần là dạng chuẩn; app cũng nhận tiền tố `data:…;base64,` và `Response.success(b64)`). `fetch` trong script ảnh không tự thử lại bằng trình duyệt ẩn. Ghép mảnh:

```javascript
function execute(link) {
    var res = fetch(link);
    if (!res.ok) return Response.error("HTTP " + res.status);
    var img = Graphics.createImage(res.base64());
    if (!img) return Response.error("Ảnh không giải mã được");
    var canvas = Graphics.createCanvas(img.width, img.height);
    var half = Math.floor(img.height / 2);
    // drawImage: 3, 5 hoặc 9 tham số như canvas trên web
    canvas.drawImage(img, 0, half, img.width, img.height - half, 0, 0, img.width, img.height - half);
    canvas.drawImage(img, 0, 0, img.width, half, 0, img.height - half, img.width, half);
    return canvas.capture();                    // giải phóng canvas, chỉ gọi một lần
}
```

### Video: `chap.js` + `track.js`

`chap.js` trả danh sách server `[{ title: "Server 1", data: "…" }]` (`data` là object thì app đổi thành chuỗi JSON). `track.js` nhận chuỗi `data` đó:

```javascript
function execute(data) {
    return Response.success({
        type: "native",
        data: "https://cdn.example.com/playlist.m3u8",
        host: "https://example.com",
        headers: { "Referer": "https://example.com/" },
        timeSkip: [{ fromTime: 0, toTime: 90000 }],
        subtitles: [{ data: "https://example.com/vi.vtt", type: "vtt", label: "Tiếng Việt", language: "vi" }]
    });
}
```

- `native`: URL m3u8 / mp4, chữ `#EXTM3U…`, hoặc URI `data:` chứa HLS. Thiếu `type` là `native`.
- `auto`: URL trang xem, app mở trang ẩn để dò link; dò không ra thì **báo lỗi**.
- `webview`: URL, HTML, hoặc `JSON.stringify({ data, host, embed })`; dò như `auto`, không ra thì nhúng trang. Có `embed` thì nhúng ngay trang đó, không dò.
- `type` lạ là lỗi. `timeSkip` tính bằng mili giây. Luồng tiếng rời: `audios: [{ data, type, label, language, headers }]`.

### Âm thanh

Cũng `chap.js` rồi `track.js`, nhưng app chỉ lấy nguồn đầu tiên của `chap` (rỗng thì dùng link bài). `track` thêm lời bằng `lyrics: [{ data, type, label, language }]` hoặc `lyric` + `lyricType`.

## 6. Các loại khác

- **`tts`**: `voice.js` `execute()` trả `[{ id, name, language }]` (`id` bắt buộc, không trùng). `tts.js` `execute(text, voice)` trả base64 của file âm thanh.
- **`translate`**: `language.js` trả `[{ id, name, type: "from" | "to" }]` (bỏ `type` là cả hai); `translate.js` `execute(text, from, to, source, model, style)` trả chuỗi hoặc `{ text }`, **giữ nguyên số dòng**. `model.js` / `style.js` trả `[{ id, name, description }]`. Khoá `config` trần: `max_line`, `max_length`, `support_auto_detect`.
- **`forum`**: `posts.js` `execute(url, page)` trả `{ posts, page, total_pages, headers }` kèm `next`; bài: `{ id, floor, url, is_op, time, content, content_format, signature, user, likes, reactions, reply_to, attachments }`.
- **`news`**: `article.js` `execute(url)` trả `{ name, author, cover, time, edited_time, source_name, tags, content, content_format, headers, comments }`.
- **`name`**: `name.js` `execute(url)` trả `{ title, packs: [{ title, source, content, error, link }] }`; `content` là các dòng `Trung=Nghĩa`.

### Công cụ cho Trợ lý AI (`type: "tool"`)

Mẫu: `tim.web` trong `buudvh/leech_story_ext`. `plugin.json` không có `script`, thay bằng:

```json
"needs": ["network"],
"tools": [
  {
    "name": "web_search", "title": "Tìm trên web",
    "description": "Tìm trên Google / Bing. Trả tên trang, link và đoạn tóm tắt.",
    "script": "search.js", "timeout": 60,
    "input": { "query": { "type": "string", "description": "Câu cần tìm", "required": true } }
  }
]
```

- Tối đa 4 công cụ mỗi tiện ích. `name` chỉ gồm chữ không dấu, số, `_`, `-`. `description` là thứ AI đọc để biết khi nào dùng: viết ngắn, đúng việc nó làm, đừng dặn quy trình.
- `input[].type`: `string` (tối đa 200 chữ), `number`, `boolean`, `choice` (kèm `values`), `list`, `result` (AI đưa `id` của một kết quả đã tìm, script nhận `{ title, url }`).
- `needs`: `network`, `book`, `chapter`, `names`. Không khai hoặc người dùng tắt thì không có: thiếu `network` thì `fetch` trả 403 và trình duyệt ẩn trống. Tiện ích có mạng thì `chapter`, `names` mặc định tắt.
- `sends: true` cho công cụ gửi / đổi thứ gì đó ngoài app: app hỏi người đọc trước mỗi lần chạy.
- `timeout` giây, mặc định 30, tối đa 60. Mỗi câu hỏi AI gọi được 6 lần.

Script: `execute(input, context)`. `context` chỉ có phần được phép: `book` `{ title, author, source, chapter }` (số chương đang đọc), `chapter` `{ number, text }`, `names` `[{ chinese, vietnamese }]`. Lúc Chạy thử thì `context` rỗng, nên phải kiểm trước khi đọc. Trả:

```javascript
return Response.success({
    text: "chữ cho AI đọc",
    note: "Google",                                          // hiện ở dòng bước, tối đa 40 chữ
    results: [{ title: "…", url: "https://…", summary: "…" }], // tối đa 10
    books: [{ title: "…", author: "…", cover: "…", link: "https://…" }], // tối đa 60
    images: [{ title: "…", url: "https://…", page: "https://…" }],
    table: { columns: ["A", "B"], rows: [["1", "2"]] },
    proposals: [{ type: "name", chinese: "…", vietnamese: "…", chapter: 1, reason: "…" }],
    verify: { title: "…", text: "…", button: "Mở trang", url: "https://…" }
});
```

Trường nào cũng tuỳ chọn. App tự ướm link trong `results` và `books` vào `regexp` của tiện ích truyện đã cài, link khớp thì người đọc mở thẳng được; `books` không khớp tiện ích nào thì bị bỏ. Trang đòi captcha hay đăng nhập thì trả `verify` để người đọc tự mở, đừng tìm cách vượt. `Engine.newVisibleBrowser` không dùng được ở loại này.

## 7. API trong script

### Mạng

`fetch(url, { method, headers, body, queries, timeout })`: `timeout` mili giây (mặc định 15 giây); `body` là object thì gửi dạng form, gửi JSON thì `JSON.stringify` và tự đặt `Content-Type`.

Kết quả: `ok`, `status`, `statusText`, `url`, `headers` (khoá chữ thường), `header(name)`, `html(charset)`, `text(charset)`, `json()` (ném lỗi nếu rỗng / không phải JSON), `base64()`.

- Không tới được máy chủ thì `ok` là `false`. Kiểm `res.ok`, đừng so mã lỗi cụ thể: mã này khác nhau giữa iOS và Android.
- GET không body gặp lỗi mạng, hết giờ, 403, 429, 503 được app **tự thử lại bằng trình duyệt ẩn** (trừ `tts` và script ảnh). Đừng tự viết lại bước này.
- Cần trang máy tính: `headers: { "User-Agent": UserAgent.chrome() }`.
- Cookie: `localCookie.getCookie(url)` / `setCookie(s)`.

### `Html`

`Html.parse(html)` cho document chỉ có `select`, `text`, `html`, `body`, `title` (**không** có `selectFirst`, `attr`, `getElementById`).

- Phần tử: `select`, `text`, `html`, `outerHtml`, `attr`, `ownText`, `data`, `parent`, `children`, `nextElementSibling`, `previousElementSibling`, `hasClass`, `hasAttr`, `absUrl`, `remove`, `setAttr`, `setText`, `setHtml`, `append`, `prepend`…
- Danh sách: `size()`, `length`, `get(i)`, `first()`, `last()`, `eq(i)`, `forEach`, `map`, `eachText()`, `eachAttr(name)`, `text`, `html`, `attr`, `remove`, `isEmpty()`, `array()`. Lấy phần tử bằng `get(i)`, không dùng `[i]`. Cần `filter` / `slice` thì gọi `array()` trước.
- `first()` / `get(i)` không có gì vẫn trả phần tử rỗng, **luôn truthy**: kiểm bằng `size()` hoặc `text()`, đừng `if (doc.select(x).first())`.
- Selector sai trả rỗng, không báo lỗi. Một số khối quảng cáo phổ biến bị bỏ sẵn khi parse.

### Trình duyệt ẩn

Chỉ dùng khi dữ liệu do JS của trang dựng ra và không gọi thẳng API được, vì chậm.

```javascript
function execute(url) {
    var browser = Engine.newBrowser();
    try {
        browser.launch(url, 15000);                       // trả document
        var token = browser.callJs("String(window.token || '')", 3000);
        var ok = browser.waitUrl("https?://[^/]+/api/chapter/.*", 10000);
        var doc = browser.html();
        return Response.success(doc.select("#content").html());
    } finally {
        browser.close();
    }
}
```

- `callJs` trả chuỗi. Script trả chuỗi thì về ngay; trả thứ khác thì chờ **hết** thời gian truyền vào.
- `waitUrl(mẫu hoặc mảng, ms)` trả `true` / `false`; mẫu là regex khớp **toàn bộ** URL, viết từ `https?://` tới `.*`. `urls()` cho danh sách URL đã bắt.
- Còn `launchAsync`, `loadHtml(url, html, ms)`, `block(mảng mẫu)`, `setUserAgent`, `getVariable`. `Engine.newVisibleBrowser(tiêu đề)` mở trình duyệt thật cho người dùng thao tác.

### Khác

`sleep(ms)`, `console.log`, `atob` / `btoa`, `Crypto.md5 / sha1 / sha256 / sha512 / hmacSha256 / base64Encode / base64Decode`, `UserAgent.android() / ios() / chrome() / system()`, `Qt.translate(text, to)`, `Script.execute(mã, tênHàm, …tham số)` (môi trường riêng), `Http.get(url).header(k, v).string()`.

## 8. Gỡ lỗi

App thường chạy qua LiveContainer nên không gắn debugger được. Xem log trong app: Cài đặt › **Ghi log hệ thống**. Công tắc **tự tắt mỗi lần mở app**, bật lại rồi mới thử; khi tắt chỉ dòng có `❌` được ghi.

| Dòng log | Nghĩa |
|---|---|
| `🔍 [ExtensionManager][search.js]: arguments=…` | tham số app truyền vào |
| `✅ [Tên - search] Response.success: …` | dữ liệu trả ra (tắt chế độ log gọn để thấy đủ JSON) |
| `❌ [Tên - search] Response.error: …` | lỗi script trả về |
| `💬 JS Console: …` | `console.log` |
| `❌ JSContext Exception: … at line X, column Y` | lỗi JS, kèm `🥞 JS Stacktrace` |
| `❌ [JSFetch] …` | fetch hỏng, kể cả lượt thử bằng trình duyệt ẩn |

**Kiểm tra tiện ích** soát cú pháp, `execute`, file `load`, rồi chạy thật chuỗi home, explore, genre, search, detail, page, toc, chap, track và lưu báo cáo. `tts` chỉ chạy `voice`; `forum`, `news`, `name`, `translate` chỉ soát tĩnh. Màn lỗi có nút **Mở link lỗi** để xem trang bằng trình duyệt.

| Triệu chứng | Xem trước |
|---|---|
| Danh sách chỉ có trang đầu | thiếu `next`; trang của tab có dưới 10 mục |
| Chương dính một đoạn | `chap` trả `.text()`; trang ngắt đoạn bằng thẻ khác `<br>` / `<p>` / `<div>` |
| Chữ Trung thành ký tự lạ | `res.html("gbk")` |
| Ra rỗng dù trình duyệt máy tính có | selector viết theo trang máy tính; nội dung do JS dựng |
| Tìm chữ có dấu không ra | thiếu `encodeURIComponent` |
| Sửa rồi mà app vẫn chạy bản cũ | chưa tăng `version` hoặc chưa đóng lại zip |

## 9. Bản Android

Repo `buudvh/freebook-android` chạy cùng hợp đồng tiện ích trên QuickJS, nhưng bản JS khởi tạo ở `app/src/main/assets/js/` cũ hơn iOS ở vài chỗ. Tiện ích muốn chạy cả hai thì:

- Luôn ghi rõ thời gian cho `launch` và `waitUrl` (Android mặc định 5 giây).
- Không dùng `Http…headers({…})`, `.queries()`, `.timeout()`; dùng `fetch` với `options`. Trên Android `.headers()` không nhận tham số mà gửi request ngay.
- `res.header("x")` thiếu có thể là `null` thay vì `""`; `json()` của phản hồi rỗng trả `{}` thay vì ném lỗi.
- Chỉ coi kết quả `callJs` là chuỗi.
- UA mặc định là Chrome Android, có thể nhận trang khác iOS.

## 10. Sửa môi trường JS của app

`JSExecutor` cài block Swift tên `_nativeXxx`, rồi chạy các gói `*Bootstrap` dựng API cho script. Thêm API là thêm **cả hai**: block `_native…` và hàm bọc trong bootstrap tương ứng. Giữ tương thích ngược với tiện ích đang có, không chặn main thread, và ghi bẫy mới vào `.claude/rules/extensions-js.md`.

## Soát trước khi giao

- [ ] Mỗi script có `execute`, tên file khớp `plugin.json`; `node --check` qua.
- [ ] Mọi `fetch` đều kiểm `res.ok` và trả `Response.error` có lý do.
- [ ] Danh sách có `next`; từ khoá đã mã hoá; `script` của tab nhận đúng dạng `input`.
- [ ] Mục lục từ cũ tới mới, link ổn định; chương giữ được xuống dòng.
- [ ] `browser.close()` nằm trong `finally`.
- [ ] Đã tăng `version` ở tiện ích và kho, đã đóng lại zip.
- [ ] Nói rõ phần nào đã chạy thử trên app, phần nào chưa.
