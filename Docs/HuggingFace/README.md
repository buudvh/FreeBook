---
license: other
language:
- vi
- zh
- en
- ja
tags:
- text-to-speech
- vietphrase
- tang-cong-cac
---

# TangCongCacData — dữ liệu tải về của app Tàng Công Các

Kho **duy nhất** chứa mọi dữ liệu mà app đọc truyện Tàng Công Các (FreeBook) tải về máy khi cần: giọng đọc, model
TTS, nhạc nền, từ điển dịch, model và bảng của "Lọc name local". Dữ liệu mới của app từ nay chỉ thêm vào kho này.

Gộp từ ba kho cũ (giữ nguyên, không sửa — bản app đã cài vẫn tải từ đó cho tới khi cập nhật):

| Thư mục ở đây | Lấy từ kho cũ | Commit đã chép |
|---|---|---|
| `tts/nghitts/` | [`raikiri1498/nghitts`](https://huggingface.co/raikiri1498/nghitts) (toàn bộ) | `7dee7c20415bc3873beeced928d691a4f3b0d511` |
| `tts/vieneu/` | [`raikiri1498/VieNeu-TTS`](https://huggingface.co/raikiri1498/VieNeu-TTS) (toàn bộ) | `0d5d13cecbd5eb00ce783374bd0666319975bf8b` |
| `translate/` | [`datasets/raikiri1498/vietpharse`](https://huggingface.co/datasets/raikiri1498/vietpharse) — các file `.txt` ở gốc | `0df8c84aba207a485d93737cd4b21ece1ad6ee61` |
| `name-filter/lac/` | `datasets/raikiri1498/vietpharse` — thư mục `lac/` | như trên |
| `name-filter/NameFilterJapaneseNames.json` | trước đóng trong app (`Sources/Resources/Translation/`) | — |

Mọi file chép **nguyên từng byte** (đã so sha256 với kho cũ), nên máy đã tải từ kho cũ không phải tải lại.

## Bố cục

```
tts/
  nghitts/        giọng NghiTTS (models/, models.json), thư viện phiên âm (acronyms.plist,
                  non-vietnamese-words*.plist), từ điển tiếng Nhật của VieNeu (phien-am-tieng-nhat.plist)
  vieneu/         VieNeu-TTS v3: common/, nano/, nano-coreml/, nano-static/, turbo/ — nguồn gốc,
                  giấy phép và sha256 từng file ở tts/vieneu/README.md, tts/vieneu/SHA256SUMS
  vtts/           giọng vtts Việt–Anh tải thêm (nu-en, nam-1, Ngọc Huyền) — nguồn gốc, giấy phép ở
                  tts/vtts/README.md, sha256 ở tts/vtts/SHA256SUMS
  vipocket/       model ViPocket-TTS, nguồn ở tts/vipocket/README.md
  viettiny/       bundle 24 giọng VietTiny-TTS v0.6.1, nguồn ở tts/viettiny/README.md
  donglao/        model DongLao-TTS v1 (đọc, nhân bản giọng, 40 giọng), nguồn ở tts/donglao/README.md
  music/          77 nhạc nền và tiếng môi trường, tác giả từng bài ở tts/music/CREDITS.md
translate/        vietpharse.txt (VietPhrase), phienam.txt (Phiên âm), pronouns.txt,
                  QuickTranslateRules.txt (bộ rule dịch nhanh mặc định), luatnhan.txt (đã gỡ khỏi app, giữ lưu trữ)
name-filter/
  lac/            model LAC 2.1.2 (Baidu, Apache-2.0) đã đổi định dạng + translit_latin.json (đoán tên Latin)
                  — đặc tả ở name-filter/lac/README.md
  ner/            model nhận diện tên riêng (từ hfl/rbt4), nguồn ở name-filter/ner/README.md
  NameFilterJapaneseNames.json   bảng tên Nhật của công tắc "Ưu tiên tên Nhật" (định dạng 1)
```

## App đọc thế nào

- `https://huggingface.co/raikiri1498/TangCongCacData/resolve/<revision>/<đường dẫn>`.
- Chỗ app **ghim commit** (VieNeu, Core ML, giọng vtts, LAC, mô hình đoán tên Latin, bảng tên Nhật) ghim commit của **kho này**; kèm
  sha256 + kích thước nên đổi file mà chưa đổi bản ghim trong app thì app vẫn tải bản cũ.
- Chỗ dùng `main` (NghiTTS, từ điển dịch, bộ rule mặc định) lấy bản mới nhất.
- CI `vieneu-nano-static.yml` của `buudvh/FreeBook` đẩy `tts/vieneu/nano-static/`, `tts/music/` và các file ghi công (chép từ
  `Docs/HuggingFace/` của repo app) bằng Trusted Publisher (OIDC).

## Nguồn gốc và giấy phép

Công sức làm ra dữ liệu thuộc về các tác giả dưới đây. Mỗi phần giữ giấy phép của nguồn gốc.

| Thư mục | Tác giả / nguồn | Giấy phép |
|---|---|---|
| `tts/nghitts/` | [NghiTTS](https://github.com/nghimestudio/nghitts) của nghimestudio | Apache-2.0 |
| `tts/vieneu/` | [VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS) và [sea-g2p](https://github.com/pnnbao97/sea-g2p) của Phạm Nguyễn Ngọc Bảo | Apache-2.0 |
| `tts/vtts/` | [vtts](https://github.com/tuanpmt/vtts) của tuanpmt | Apache-2.0 |
| `tts/vtts/` giọng Ngọc Huyền | FreeBook huấn luyện từ dữ liệu [ngochuyen_voice](https://huggingface.co/datasets/pnnbao-ump/ngochuyen_voice) của pnnbao-ump | CC BY-NC 4.0, chỉ dùng phi thương mại |
| `tts/vipocket/` | [ViPocket-TTS](https://huggingface.co/mahpaoh/ViPocket-TTS-v2) của HoaPham98 | CC BY-NC 4.0, chỉ dùng phi thương mại |
| `tts/viettiny/` | [VietTiny-TTS](https://huggingface.co/anhnq1130/VietTiny-TTS) của anhnq1130 / quzanh1130; lexicon từ [sea-g2p](https://github.com/pnnbao97/sea-g2p) | Apache-2.0 |
| `tts/donglao/` | [DongLao-TTS](https://github.com/DongLaoAI/donglao-tts) của DongLaoAI | MIT |
| `tts/music/` | Kevin MacLeod (incompetech.com) và các tác giả trên Freesound | CC BY 4.0 / CC0 1.0 |
| `name-filter/lac/` | [LAC 2.1.2](https://github.com/baidu/lac) của Baidu | Apache-2.0 |
| `name-filter/ner/` | [`hfl/rbt4`](https://huggingface.co/hfl/rbt4) của HFL, FreeBook huấn luyện tiếp | Apache-2.0 |
| `name-filter/NameFilterJapaneseNames.json` | FreeBook tổng hợp, một phần từ mecab-ipadic (Nara Institute of Science and Technology) | giấy phép mecab-ipadic, kèm ở `Docs/ThirdParty/mecab-ipadic-COPYING.txt` của repo app |
| `translate/` | bộ luật dịch nhanh của FreeBook; VietPhrase, âm Hán Việt, đại từ chưa xác định được tác giả gốc | xem `translate/README.md` |
