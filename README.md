# Tàng Công Các

Ứng dụng iOS để đọc truyện chữ, đọc truyện tranh và xem phim, viết bằng SwiftUI + SwiftData.

- **Nguồn nội dung:** web, qua tiện ích JavaScript (theo hợp đồng `extension-api.md` của Darkrai9x) hoặc nguồn sách Legado.
- **Truyện chữ:** dịch convert bằng VietPhrase, đọc thành tiếng bằng nhiều engine TTS (có engine offline chạy ONNX ngay trên máy), có trợ lý AI ngay trong màn đọc.

Thông tin dự án:
- **Tên:** tên hiển thị là **Tàng Công Các**. Tên kỹ thuật (target, scheme, module, bundle id, khoá lưu trữ, đường dẫn dữ liệu) vẫn là `FreeBook`.
- **Nền tảng:** iOS **17.0+** · Swift / SwiftUI / SwiftData · dự án sinh bằng **XcodeGen**.
- **Bản phát hành:** **IPA unsigned** do GitHub Actions đóng gói, cài qua **LiveContainer** (có nguồn cập nhật) hoặc sideload.

---

## Cài đặt và cập nhật

- **Nguồn LiveContainer** (định dạng AltStore): `https://raw.githubusercontent.com/buudvh/FreeBook/source/apps.json`. Thêm một lần trong LiveContainer, các bản sau tự hiện ở đó.
- **Mỗi lượt build xanh trên `main`:**
  - tạo GitHub Release `build-<số build>` kèm IPA, chỉ giữ **5** bản mới nhất;
  - gửi tin Telegram liệt kê đủ các commit của lượt đó.
- **Số phiên bản** lấy theo bản đầu của [`Docs/CodeGraph/CHANGELOG.md`](Docs/CodeGraph/CHANGELOG.md). **Số build** là số lượt chạy CI.
- **Báo bản mới trong app:**
  - App kiểm tra mỗi lần mở, và khi quay lại app sau hơn 30 phút.
  - Có bản mới thì hiện dải báo ở Kệ sách, một hàng ở Cài đặt › Thông Tin và chấm đỏ trên tab Cài đặt.
  - Bấm dòng "Phiên bản ứng dụng" để kiểm tra tay.
  - App không tự cài bản mới được, phải vào LiveContainer để cập nhật.

---

## Tính năng

### Nguồn và thư viện
- **Tiện ích JavaScript:**
  - Cài từ kho trực tuyến, tự kiểm tra cập nhật.
  - Mỗi tiện ích có `search` / `home` / `explore` / `genre` / `detail` / `toc` / `chap`, cho truyện chữ, truyện tranh hoặc video.
  - Có trình soạn script tô màu cú pháp và bộ kiểm tra tiện ích chạy hàng loạt.
  - Cấu hình riêng từng tiện ích: chặn quảng cáo, chế độ máy tính, dịch trang, kiểu thu nhỏ video…
- **Nguồn sách Legado**, có trình duyệt đăng nhập riêng.
- **Khám phá và tìm kiếm** trên nhiều nguồn cùng lúc. Lọc nội dung nhạy cảm (NSFW) theo nguồn hoặc theo từng truyện.
- **Kệ sách, Lịch sử, Bộ sưu tập:**
  - Ghim truyện, sửa thông tin truyện.
  - **Đổi nguồn** có ghi nhật ký: app tắt giữa chừng thì lần mở sau tự hoàn tất hoặc tự hoàn tác.
  - Truyện mất nguồn (tiện ích đã gỡ) được gợi ý chuyển sang tiện ích khác khớp link.
- **Tải offline** chạy nền. Mặc định tải tuần tự từng truyện để không bị trang nguồn chặn (cố ý). Chọn được 2–3 luồng và thời gian nghỉ, nhớ theo từng nguồn.
- **Hộp thư chương mới**: tự kiểm tra truyện đang theo dõi có chương mới.
- **Nhập:**
  - TXT, EPUB, DOCX, FB2, MOBI, PDF, HTML;
  - ZIP/CBZ ảnh thành truyện tranh;
  - MP4/MOV/M4V, hoặc ZIP chứa video, thành **một phim nhiều tập**.
- **Xuất:** TXT, EPUB, FB2, MOBI; truyện tranh ra CBZ/PDF; video đã tải.
- **Sao lưu / khôi phục** thư viện, chương, ảnh bìa, từ điển, tiện ích và cài đặt. Lưu cục bộ, lên **Google Drive** (có tự động sao lưu) hoặc qua **Telegram bot**.
- **Màn Dung lượng:**
  - đo dung lượng từng loại dữ liệu;
  - hiện ngay số đo lần trước, đo lại ngầm;
  - xoá được cache ảnh truyện tranh, file xuất và log.
- **Mở lại mục đang đọc / xem dở** khi mở app (tuỳ chọn, bỏ qua nội dung 18+).
- Tự dọn truyện cũ không đọc, theo chính sách cấu hình được.

### Trình đọc truyện chữ
- **Trang đọc** dựng trên `UITextView` (TextKit 1): tuỳ chỉnh font, cỡ chữ, giãn dòng, màu nền. Menu chọn chữ riêng thay menu hệ thống.
- **Tra nghĩa** ngay trên đoạn chọn: Hán-Việt, VietPhrase, nghĩa chi tiết. Sửa từ điển hoặc thêm luật ngay tại chỗ.
- **Công cụ trong chương:** tìm trong chương, xoá dòng rác, sao chép bản gốc.
- **Mục lục** dùng chung một kiểu panel ở Chi tiết, Reader và truyện tranh: có số thứ tự, có tìm kiếm, đảo được thứ tự.
- **Tiến độ đọc** lưu tự động: chờ ngắt rồi mới ghi, ghi ngay khi app vào nền.

### Truyện tranh
- Chạm để bật/tắt thanh điều khiển, chạm đúp để phóng to. Đổi chương bằng nút ở thanh dưới hoặc mục lục.
- Tải ảnh offline, có cache ảnh. Ảnh đi đường riêng, không qua pipeline văn bản.

### Video
- **Màn xem kiểu trình phát dọc:**
  - khung phim 16:9, thể loại dạng nhãn #, tên phim;
  - hàng nút Trên kệ / Tải / Đổi nguồn / Chia sẻ;
  - lưới chọn server, dải tập chia theo nhóm, bình luận;
  - đề xuất kiểu bảng tin. Bấm một phim đề xuất là đổi sang phim đó ngay tại chỗ.
- **Mở phim:** tự phát khi mở (tuỳ chọn). Tắt tiếng khi mở (tuỳ chọn, mặc định chỉ phim 18+). Phim đang tắt tiếng thì TTS vẫn đọc song song.
- **Điều khiển khi xem:**
  - tốc độ, phụ đề, khung hình;
  - chất lượng HLS, nhớ theo từng tiện ích;
  - vuốt để chỉnh độ sáng / âm lượng;
  - nút Toàn màn tự xoay theo khung phim.
- **Thu nhỏ:** **Hình trong hình (PiP)**, phát nền ở hub nổi. Vuốt xuống thì thu nhỏ vào hub hoặc PiP, tuỳ cài đặt.
- **Tải phim offline:** HLS được tải từng đoạn rồi phát lại qua server nội bộ `127.0.0.1`. MP4 phát thẳng từ file.

### Dịch thuật
- **VietPhrase:**
  - từ điển Hán-Việt / VietPhrase / Names;
  - từ điển riêng theo từng truyện;
  - nhập / xuất / chia sẻ từ điển.
- **Luật dịch nhanh:** bộ luật viết lại câu.
  - Có trình soạn, trình thử, chẩn đoán lỗi, độ ưu tiên, bật/tắt theo truyện.
  - Có bộ luật riêng cho tên chương.
  - Token trong luật: `<any>`, `<START>` / `<END>`, ngoặc `<[>` `<]>`…
  - Có trang hướng dẫn viết luật ngay trong app.
- **Khác:** bộ lọc rác nội dung, luật mục lục, phạm vi dịch theo nguồn, chuyển phồn thể sang giản thể theo truyện.

### Đọc thành tiếng (TTS)

| Engine | Mô tả |
|---|---|
| **NghiTTS** | Piper chạy ONNX Runtime + eSpeak NG, hoàn toàn offline |
| **VieNeu** | Model tiếng Việt offline (ONNX), thư viện giọng, **nhân bản giọng** từ bản ghi âm, từ điển tiếng Nhật |
| **vtts** | Model nhỏ đọc tiếng Việt lẫn tiếng Anh, offline |
| **ViPocket** | Model Việt và Anh, hai giọng, offline |
| **DongLao** | Model Việt và Anh, 40 giọng có sẵn, nhân bản giọng, offline |
| **Siri** | `AVSpeechSynthesizer` của iOS |
| **Tiện ích** | TTS do tiện ích JavaScript tự định nghĩa |

- **Tiền xử lý văn bản:**
  - đọc số tiếng Việt;
  - phiên âm từ tiếng Anh / Nhật;
  - luật regex;
  - từ điển thay thế, dùng chung hoặc theo truyện;
  - phiên âm lại hàng loạt.
- **Khi đọc:** highlight đoạn đang đọc trong trang đọc, tự chuyển chương, tải trước chương kế. Điều khiển được từ màn hình khoá và tai nghe. Có widget TTS nổi và hẹn giờ.
- **Nhạc nền khi nghe truyện:** 77 bản nhạc và tiếng môi trường chia nhóm, tải từng tiếng khi chọn, hoặc thêm file của mình. Tác giả ở mục [Ghi công](#ghi-công).
- Quản lý / tải model TTS ngay trong app.

### Trợ lý AI
- **Chat về chương đang đọc:** gợi ý nhanh, nhiều phiên chat, bộ nhớ AI theo truyện, tự nén ngữ cảnh.
- **Quét tên riêng** qua nhiều chương, duyệt lại rồi đưa vào từ điển Names.
- **Nhà cung cấp:**
  - Google Gemini: qua API, hoặc **Gemini Web** đăng nhập tài khoản, không cần key;
  - Chế độ AI của Google;
  - OpenAI, Anthropic Claude, OpenRouter, DeepSeek, Groq, Ollama;
  - endpoint tuỳ chỉnh tương thích OpenAI.
- AI chạy theo từng truyện, kết quả chưa xem được giữ lại trên hub nổi.

### Trình duyệt
- **Nhiều tab:** dùng để vượt Cloudflare và đăng nhập trang nguồn. Thu nhỏ thành widget nổi được.
- **Chặn quảng cáo** bằng bộ lọc AdGuard (`WKContentRuleList`), tự cập nhật bộ lọc.
- **Chỉnh riêng theo tên miền:** chế độ máy tính, chặn quảng cáo, dịch trang.
- **Dịch trang** bằng VietPhrase, có menu nhấn giữ riêng.

### Giao diện
- Màu nhấn tuỳ chọn, thanh tab tự vẽ, menu ba chấm dạng ngăn kéo kính mờ.
- **Hub nổi** gom các tiến trình đang chạy: TTS, tải, AI, video, kiểm tra nguồn.

### Dành cho người viết tiện ích
- Mẫu `plugin.json` và từng script: [`.agents/skills/extension_helper/SKILL.md`](.agents/skills/extension_helper/SKILL.md).
- **API JS có sẵn:**
  - `Html`, `Engine`, `fetch` (lỗi thì tự thử lại qua browser ẩn), `Crypto`;
  - `localStorage`, `Qt`;
  - `load('x.js')`, kèm `crypto.js` (CryptoJS) dựng sẵn.

---

## Build

Chỉ build được trên **macOS** với Xcode (CI dùng `macos-15`). `FreeBook.xcodeproj` **không** được commit, luôn sinh từ `project.yml`.

```bash
brew install xcodegen
xcodegen generate          # chạy lại mỗi khi thêm / xoá / đổi tên file Swift
xcodebuild build -project FreeBook.xcodeproj -scheme FreeBook \
  -destination 'platform=iOS Simulator,name=iPhone 15'
```

- **Dependencies** khai SPM trong `project.yml`, Xcode tự tải:
  - **SwiftSoup**, **ZIPFoundation**, **ONNX Runtime**, **espeak-ng-spm** (+ `libsqlite3`);
  - **SafariConverterLib** 4.3.1, giấy phép GPL-3.0. Thư viện này có build plugin nên dòng lệnh cần `-skipPackagePluginValidation`.
- Target đặt `CODE_SIGNING_ALLOWED: NO`.
- **Phiên bản:** bản build tay mang mặc định `1.3.0 (1)` của `project.yml`. Chỉ CI mới đặt số phiên bản thật.

### CI

[`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) chạy khi push `Sources/**` hoặc `project.yml` lên `main`, theo các bước:

1. Lấy số phiên bản từ CHANGELOG, số build từ số lượt chạy.
2. `xcodegen generate` → `xcodebuild archive` unsigned → đóng gói IPA kèm `espeak-ng-data`.
3. Đăng GitHub Release và ghi `apps.json` lên nhánh `source`. Không sửa tay nhánh này.
4. Gửi IPA lên Telegram kèm danh sách commit. Tin được cắt cho vừa giới hạn và gửi lại khi lỗi.

CI **chỉ chứng minh biên dịch được**, không chạy test hay kiểm tra kiến trúc.

---

## Cấu trúc mã nguồn

```
Sources/
├── App/        FreeBookApp.swift — ModelContainer, cổng nạp từ điển, migration khởi động
├── Common/     tiện ích dùng chung, ImageCacheManager, ToastManager, AppVersionInfo
├── Models/     4 @Model SwiftData (Book, BookCollection, Chapter, DownloadTaskModel), bản ghi tiện ích (JSON),
│               nguồn Legado, DTO, từ điển
├── Services/
│   ├── AI/              client các nhà cung cấp, Gemini Web, quét tên riêng, lịch sử chat
│   ├── AppUpdate/       đọc nguồn apps.json, báo bản mới
│   ├── Backup/          sao lưu cục bộ, Google Drive, Telegram
│   ├── Books/           transaction coordinator cho sách, gắn lại nguồn
│   ├── Browser/         chặn quảng cáo AdGuard, dịch trang, menu nhấn giữ, chính sách nội dung web
│   ├── ChapterText/     ChapterContentRepository, ChapterTextNormalizer, ChapterStore (sqlite)
│   ├── Comic/ Video/    tải ảnh / phim offline, phiên phát video, PiP, màn xem
│   ├── Download/        DownloadManager, BookDownloadWorker, BookStorageManager, đổi nguồn
│   ├── Export/ Import/  các định dạng xuất / nhập
│   ├── Extensions/      JSExecutor + bootstrap API JS, kho tiện ích
│   ├── LegadoSource/    engine nguồn Legado
│   ├── Storage/         màn Dung lượng
│   ├── TTS/             TTSManager + NghiTTS, VieNeu, vtts, Siri, Ext, Preprocessing
│   ├── Translation/     VietPhrase, luật dịch nhanh
│   └── …                Cleanup, Diagnostics, Images, Logging, NewChapters, ReadingProgress
└── Views/      SwiftUI theo màn hình: Shelf, BookDetail, Reader (+AI), ComicReader, VideoPlayer,
                Discovery, Search, Download, Dictionary, Extensions, Settings, FloatingHub,
                TTSWidget, ContentRouting, Common
```

**Dữ liệu app** nằm dưới `Application Support`:

| Đường dẫn | Nội dung |
|---|---|
| `library.db` | SwiftData |
| `chapters/chapter_store.sqlite` | mục lục chương |
| `books/*.bin` | nội dung chương |
| `covers/` | ảnh bìa |
| `extensions/` | script và icon của tiện ích |
| `extension_store/` | tiện ích đã cài, kho, `localStorage` |
| `comics/` | ảnh truyện tranh tải offline |
| `videos/` | phim tải offline |
| `adblock/` | bộ lọc chặn quảng cáo |
| `translate/` | từ điển và luật dịch |
| `FreeBook/TTS/` | dữ liệu TTS |
| `app_logs.txt` (+ file xoay vòng) | log |

Hai thư mục nằm ngoài `Application Support`:
- `Documents/Exports/`: file xuất.
- `Caches/comic_images/`: cache ảnh truyện tranh, hệ điều hành được phép xoá.

**Luồng xử lý trung tâm** của truyện chữ: **normalize → paragraph → chunk → highlight**. `ChapterTextNormalizer` là nguồn duy nhất chuẩn hoá text chương, Reader và TTS dùng chung một `ChapterDocument`. Ảnh truyện tranh và phim không đi qua luồng này.

---

## Đóng góp

Đọc trước khi sửa code:

1. [`CLAUDE.md`](CLAUDE.md) / [`AGENTS.md`](AGENTS.md): tổng quan kiến trúc, bất biến và các bẫy đã biết.
2. [`Docs/CodeGraph/rules.md`](Docs/CodeGraph/rules.md): quy chuẩn kỹ thuật chung, thẩm quyền cao nhất; quy chuẩn riêng từng phân hệ ở [`Docs/CodeGraph/rules/`](Docs/CodeGraph/rules).
3. [`Docs/CodeGraph/CHANGELOG.md`](Docs/CodeGraph/CHANGELOG.md): lịch sử thay đổi `[1.3.NNN]`. Tiêu đề entry trùng subject commit, và bản đầu tiên là số phiên bản của lượt build kế.

Công cụ kiểm tra chạy được trên mọi nền tảng:

```bash
python Scripts/check_architecture.py   # luật kích thước file, 1 type chính/file, tách View–SwiftData, Service không import SwiftUI
codegraph explore "<câu hỏi hoặc tên symbol>"
```

Quy ước chính:
- File Swift mới ≤ 400 dòng, mỗi file một type chính.
- View không ghi SwiftData trực tiếp mà qua `*TransactionCoordinator`.
- Log chỉ qua `AppLogger.shared.log(...)`.
- Comment và chuỗi giao diện viết tiếng Việt.

---

## Ghi công

Dữ liệu app tải về nằm ở kho [`raikiri1498/TangCongCacData`](https://huggingface.co/raikiri1498/TangCongCacData). Công sức làm ra chúng thuộc về các tác giả dưới đây, mỗi phần giữ giấy phép của nguồn gốc.

### Giọng đọc và model TTS

| Dữ liệu | Tác giả / nguồn | Giấy phép |
|---|---|---|
| 20 giọng NghiTTS và từ điển viết tắt | nghimestudio: [nghitts](https://github.com/nghimestudio/nghitts), xây trên [Piper](https://github.com/OHF-Voice/piper1-gpl) của OHF-Voice, huấn luyện tiếp từ [checkpoint Piper](https://huggingface.co/datasets/rhasspy/piper-checkpoints) của Rhasspy | Apache-2.0. Tác giả nhắc người dùng tự chịu trách nhiệm về luật giọng nói và nội dung |
| VieNeu-TTS v3 Nano, Turbo | Phạm Nguyễn Ngọc Bảo: [VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS), [Nano](https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Nano), [Turbo](https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Turbo); bản Turbo dùng codec [MOSS-Audio-Tokenizer-Nano](https://huggingface.co/OpenMOSS-Team/MOSS-Audio-Tokenizer-Nano) của OpenMOSS-Team | Apache-2.0 |
| Bộ phiên âm `sea_g2p` | Phạm Nguyễn Ngọc Bảo: [sea-g2p](https://github.com/pnnbao97/sea-g2p) | Apache-2.0 |
| Giọng vtts nu-en, nam-1 | [tuanpmt/vtts](https://github.com/tuanpmt/vtts), kèm từ điển CMUdict của Carnegie Mellon University | Apache-2.0; CMUdict: BSD 2 điều khoản |
| Giọng vtts Ngọc Huyền | FreeBook huấn luyện từ dữ liệu [ngochuyen_voice](https://huggingface.co/datasets/pnnbao-ump/ngochuyen_voice) của pnnbao-ump, dùng thêm [VoxCPM2](https://github.com/OpenBMB/VoxCPM) của OpenBMB và checkpoint Piper vais1000 | [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/), **chỉ dùng phi thương mại** |
| ViPocket-TTS v2 | HoaPham98: [ViPocket-TTS-v2](https://huggingface.co/mahpaoh/ViPocket-TTS-v2) | CC BY-NC 4.0, **chỉ dùng phi thương mại** |
| DongLao-TTS v1 | DongLaoAI: [donglao-tts](https://github.com/DongLaoAI/donglao-tts); FreeBook đổi định dạng và nén lại. Dữ liệu huấn luyện của tác giả có [HiFiTTS-2](https://arxiv.org/abs/2506.04152) của NVIDIA (CC BY 4.0) | MIT |

### Từ điển và model lọc tên

| Dữ liệu | Tác giả / nguồn | Giấy phép |
|---|---|---|
| Model tách từ LAC 2.1.2 | Baidu: [baidu/lac](https://github.com/baidu/lac); FreeBook đổi định dạng | Apache-2.0 |
| Model nhận diện tên riêng | HFL: [hfl/rbt4](https://huggingface.co/hfl/rbt4); FreeBook huấn luyện tiếp và nén lại | Apache-2.0 |
| Bảng tên Nhật | FreeBook tổng hợp, một phần từ mecab-ipadic của Nara Institute of Science and Technology | [mecab-ipadic](Docs/ThirdParty/mecab-ipadic-COPYING.txt) |
| Từ điển phiên âm từ nước ngoài | cùng tên với `non-vietnamese-words.csv` của [NghiTTS](https://github.com/nghimestudio/nghitts), cách đọc trong app đã khác bản đó | Apache-2.0 với phần của NghiTTS |
| Từ điển phiên âm tiếng Nhật, bộ luật dịch nhanh, model đoán tên Latin | FreeBook | |
| VietPhrase, âm Hán Việt, đại từ | chưa xác định được tác giả gốc | chưa xác định |

### Nhạc nền và tiếng môi trường

- **34 bản nhạc** của **Kevin MacLeod** ([incompetech.com](https://incompetech.com)), giấy phép [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Ghi công từng bài: "<Tên bản gốc>" Kevin MacLeod (incompetech.com), Licensed under Creative Commons: By Attribution 4.0.
- **Tiếng mõ** ("Fischtrommel_Muyu.mp3") của **the_very_Real_Horst**, [Freesound 205999](https://freesound.org/people/the_very_Real_Horst/sounds/205999/), giấy phép CC BY 4.0.
- **40 tiếng môi trường** từ [Freesound](https://freesound.org), giấy phép [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). CC0 không bắt ghi công, tên tác giả vẫn ghi ở bảng dưới để cảm ơn.
- **2 tiếng ồn** (ồn nâu, ồn hồng) do FreeBook tự tạo, CC0 1.0.
- **Thay đổi so với bản gốc:** cắt một đoạn 12 đến 60 giây, trộn đuôi vào đầu để lặp không hở, cân lại âm lượng, nén AAC 96 kbps.

<details>
<summary>Danh sách đủ 77 tiếng</summary>

| Tên trong app | Tên bản gốc | Tác giả | Nguồn | Giấy phép |
|---|---|---|---|---|
| Cổ phong | Eastern Thought | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100682) | CC BY 4.0 |
| Giang hồ | Mountain Emperor | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1700012) | CC BY 4.0 |
| Sa trường | Big Mojo | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100306) | CC BY 4.0 |
| Sơn thủy | Ishikari Lore | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100192) | CC BY 4.0 |
| Suối đàn | Ripples | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100691) | CC BY 4.0 |
| Trà lâu | Shenyang | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1600066) | CC BY 4.0 |
| Tiếng sáo | Nu Flute | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100680) | CC BY 4.0 |
| Quê nhà | Cattails | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100743) | CC BY 4.0 |
| Tĩnh tâm | That Zen Moment | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN2400001) | CC BY 4.0 |
| Tây Vực | Tabuk | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100818) | CC BY 4.0 |
| Ốc đảo | Desert City | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100564) | CC BY 4.0 |
| Anh đào | Senbazuru | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100821) | CC BY 4.0 |
| Ma pháp | Magistar | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1900003) | CC BY 4.0 |
| Tinh linh | Frozen Star | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100356) | CC BY 4.0 |
| Ngân hà | Mesmerizing Galaxy | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN2300011) | CC BY 4.0 |
| U ám | SCP-x2x (Unseen Presence) | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN2000008) | CC BY 4.0 |
| Nhà hoang | This House | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1500055) | CC BY 4.0 |
| Trinh thám | Half Mystery | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1900009) | CC BY 4.0 |
| Jazz đêm | Deadly Roulette | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1600033) | CC BY 4.0 |
| Đô thị | Backbay Lounge | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1700068) | CC BY 4.0 |
| Phố chiều | Sidewalk Shade - slower | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1200104) | CC BY 4.0 |
| Sử thi | Long Road Ahead | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100588) | CC BY 4.0 |
| Chiến trường | Clash Defiant | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1600003) | CC BY 4.0 |
| Tình yêu | Reawakening | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1400017) | CC BY 4.0 |
| Song cầm | Canon in D for Two Harps | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN2000015) | CC BY 4.0 |
| Hồi ức | Night Vigil | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1900047) | CC BY 4.0 |
| Hoài niệm | Danse Morialta | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1200026) | CC BY 4.0 |
| Thư thái | Clear Air | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100626) | CC BY 4.0 |
| Hài hước | Batty McFaddin - Slower | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1200107) | CC BY 4.0 |
| Cổ tích | The Path of the Goblin King | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100873) | CC BY 4.0 |
| Phiêu lưu | Adventures in Adventureland | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN2100029) | CC BY 4.0 |
| Cổ điển | Gymnopedie No. 1 | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100787) | CC BY 4.0 |
| Dạo khúc | Prelude in C (BWV 846) | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1100689) | CC BY 4.0 |
| Lo-fi đêm | Past Sadness | Kevin MacLeod | [trang gốc](https://incompetech.com/music/royalty-free/index.html?isrc=USUAN1900007) | CC BY 4.0 |
| Mưa rơi | 20260531 Raining in Bangkok 01 | kijjaz | [trang gốc](https://freesound.org/people/kijjaz/sounds/856405/) | CC0 1.0 |
| Mưa mái hiên | Rain on Shed Roof | timothyd4y | [trang gốc](https://freesound.org/people/timothyd4y/sounds/527499/) | CC0 1.0 |
| Mưa giông | 1st June 2016 thunderstorm in Pécel, Hungary part 1. | csengeri | [trang gốc](https://freesound.org/people/csengeri/sounds/346893/) | CC0 1.0 |
| Gió núi | mountain wind heavy strong gusts Swiss Alps.flac | kyles | [trang gốc](https://freesound.org/people/kyles/sounds/454092/) | CC0 1.0 |
| Chim rừng | forest-birds3a.WAV | pborel | [trang gốc](https://freesound.org/people/pborel/sounds/474342/) | CC0 1.0 |
| Suối chảy | stream2.wav | gluckose | [trang gốc](https://freesound.org/people/gluckose/sounds/333987/) | CC0 1.0 |
| Sông nước | Saliouse river murmur 1 | bruno.auzet | [trang gốc](https://freesound.org/people/bruno.auzet/sounds/730154/) | CC0 1.0 |
| Sóng biển | ocean waves at cabo da roca portugal.wav | Ninochka | [trang gốc](https://freesound.org/people/Ninochka/sounds/440712/) | CC0 1.0 |
| Lửa trại | campfire medium slight forest slap echo.flac | kyles | [trang gốc](https://freesound.org/people/kyles/sounds/453784/) | CC0 1.0 |
| Lò sưởi | fire in fireplace close2 more active.flac | kyles | [trang gốc](https://freesound.org/people/kyles/sounds/454017/) | CC0 1.0 |
| Đêm dế | Crickets At Night - Raw sound | Defelozedd94 | [trang gốc](https://freesound.org/people/Defelozedd94/sounds/522299/) | CC0 1.0 |
| Hang động | Drops in the small cave | Selector | [trang gốc](https://freesound.org/people/Selector/sounds/402929/) | CC0 1.0 |
| Phố xá | street_ambience_day.wav | ivolipa | [trang gốc](https://freesound.org/people/ivolipa/sounds/261472/) | CC0 1.0 |
| Quán cà phê | Ambience-cafe001.wav | samyi | [trang gốc](https://freesound.org/people/samyi/sounds/382314/) | CC0 1.0 |
| Tàu hỏa | Riding Train interior recording | gecop | [trang gốc](https://freesound.org/people/gecop/sounds/525058/) | CC0 1.0 |
| Tiếng ồn nâu | Brown noise | FreeBook | tạo bằng `Scripts/generate_noise_sounds.sh` | CC0 1.0 |
| Tiếng ồn hồng | Pink noise | FreeBook | tạo bằng `Scripts/generate_noise_sounds.sh` | CC0 1.0 |
| Mưa mái tôn | rain light on tin roof soft.flac | kyles | [trang gốc](https://freesound.org/people/kyles/sounds/451152/) | CC0 1.0 |
| Mưa ngoài hiên | Rain from inside.wav | allrealsound | [trang gốc](https://freesound.org/people/allrealsound/sounds/161705/) | CC0 1.0 |
| Mưa trên xe | Car Rain Interior | nick121087 | [trang gốc](https://freesound.org/people/nick121087/sounds/342461/) | CC0 1.0 |
| Giọt nước | Rain Water Dripping Softly | florianreichelt | [trang gốc](https://freesound.org/people/florianreichelt/sounds/459983/) | CC0 1.0 |
| Thác nước | Waterfall | nsmusic | [trang gốc](https://freesound.org/people/nsmusic/sounds/321886/) | CC0 1.0 |
| Lá xào xạc | Forest, close up of trees rustling in the wind.wav | Anya_Media | [trang gốc](https://freesound.org/people/Anya_Media/sounds/523389/) | CC0 1.0 |
| Ve sầu | forest_cicada_loop.flac | Nimlos | [trang gốc](https://freesound.org/people/Nimlos/sounds/422048/) | CC0 1.0 |
| Ếch nhái | FrogsAndCrickets_ExcerptB_JMA_24Bit_48k.wav | greysound | [trang gốc](https://freesound.org/people/greysound/sounds/32655/) | CC0 1.0 |
| Hải âu | Seagull on beach | squashy555 | [trang gốc](https://freesound.org/people/squashy555/sounds/353416/) | CC0 1.0 |
| Phố cổ Hà Nội | Walking through Hanoi Old Town, Vietnam | delfieldrecordings | [trang gốc](https://freesound.org/people/delfieldrecordings/sounds/842036/) | CC0 1.0 |
| Đường phố Hà Nội | Traffic In Hanoi | _Evile | [trang gốc](https://freesound.org/people/_Evile/sounds/854365/) | CC0 1.0 |
| Xe cộ Sài Gòn | HCMC_traffic.WAV | polymorpheva | [trang gốc](https://freesound.org/people/polymorpheva/sounds/666730/) | CC0 1.0 |
| Chợ Bến Thành | Vietnam Streetmarket (Benh Thanh Market in HCMC) | alexandereberle | [trang gốc](https://freesound.org/people/alexandereberle/sounds/447777/) | CC0 1.0 |
| Sân chùa | Ambience from Bach Ma Temple, Hanoi, Vietnam | delfieldrecordings | [trang gốc](https://freesound.org/people/delfieldrecordings/sounds/842051/) | CC0 1.0 |
| Tiếng mõ | Fischtrommel_Muyu.mp3 | the_very_Real_Horst | [trang gốc](https://freesound.org/people/the_very_Real_Horst/sounds/205999/) | CC BY 4.0 |
| Rót trà | Pouring tea.wav | BeeProductive | [trang gốc](https://freesound.org/people/BeeProductive/sounds/395615/) | CC0 1.0 |
| Bếp xèo xèo | Bacon Sizzling | timothyd4y | [trang gốc](https://freesound.org/people/timothyd4y/sounds/468911/) | CC0 1.0 |
| Nồi cơm sôi | Vintage Rice Cooker Asian Steaming Pot | Andron827 | [trang gốc](https://freesound.org/people/Andron827/sounds/712382/) | CC0 1.0 |
| Quét nhà | Broom sweeping floor.wav | SavReese | [trang gốc](https://freesound.org/people/SavReese/sounds/595485/) | CC0 1.0 |
| Lau nhà | Mopping the floor.wav | BeeProductive | [trang gốc](https://freesound.org/people/BeeProductive/sounds/395603/) | CC0 1.0 |
| Tiệm cắt tóc | Scissors Stereo Haircut ASMR.wav | RossJuterbock | [trang gốc](https://freesound.org/people/RossJuterbock/sounds/543479/) | CC0 1.0 |
| Đồng hồ | small clock in room | Yuval | [trang gốc](https://freesound.org/people/Yuval/sounds/211192/) | CC0 1.0 |
| Lật trang | Turning Pages and Flipping through Pages | El_Wilk | [trang gốc](https://freesound.org/people/El_Wilk/sounds/220828/) | CC0 1.0 |
| Bút chì | pencil on paper.wav | BeeProductive | [trang gốc](https://freesound.org/people/BeeProductive/sounds/395611/) | CC0 1.0 |
| Máy đánh chữ | Typewriter | exterminat | [trang gốc](https://freesound.org/people/exterminat/sounds/164807/) | CC0 1.0 |
| Bàn phím | Computer Keyboard - typing sounds.wav | yottasounds | [trang gốc](https://freesound.org/people/yottasounds/sounds/380135/) | CC0 1.0 |

</details>
