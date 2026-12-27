---
license: apache-2.0
---

# tts/nghitts — giọng NghiTTS và từ điển phiên âm

- **Tác giả**: **nghimestudio**, https://github.com/nghimestudio/nghitts
- **Giấy phép**: Apache-2.0 (`LICENSE`). Tác giả nhắc người dùng tự chịu trách nhiệm về luật giọng nói và nội dung khi
  dùng âm thanh tạo ra.
- **Nền**: Piper của OHF-Voice, https://github.com/OHF-Voice/piper1-gpl; giọng huấn luyện tiếp từ checkpoint của Rhasspy,
  https://huggingface.co/datasets/rhasspy/piper-checkpoints

| File | Nguồn | Thay đổi của FreeBook |
|---|---|---|
| `models/*.onnx`, `*.onnx.json` | 20 giọng của NghiTTS | đổi tên file |
| `acronyms.plist` | `public/acronyms.csv` | đổi sang plist |
| `non-vietnamese-words.plist` | `public/non-vietnamese-words.csv` | đổi sang plist. Cách đọc ở đây đã khác file gốc |
| `phien-am-tieng-nhat.plist` | FreeBook | lọc từ Nhật trong file trên rồi phiên âm lại bằng `Scripts/rebuild_vieneu_japanese_dictionary.py` của repo app |
