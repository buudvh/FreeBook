---
license: other
---

# tts/nghitts — giọng NghiTTS và từ điển phiên âm

## Giọng (`models/`)

- **Tác giả**: NghiTTS của **nghimestudio**, https://github.com/nghimestudio/nghitts
- **Nền**: huấn luyện tiếp từ checkpoint Piper của dự án Rhasspy, https://huggingface.co/datasets/rhasspy/piper-checkpoints
- **Đối chiếu**: 19 trong 20 file `.onnx` trùng sha256 với bản lưu https://huggingface.co/doof-ferb/nghitts-copy.
  Riêng `duy_onyx_moi.onnx` không có ở bản lưu đó nên chưa xác nhận được nguồn.
- **Giấy phép**: README của tác giả ghi miễn phí, mã nguồn mở, được dùng thương mại, và người dùng tự chịu trách nhiệm
  về luật giọng nói, nội dung. Tên giấy phép cụ thể chưa xác nhận được; hai bản lưu trên Hugging Face ghi Apache-2.0.

File ở đây chỉ đổi tên, không sửa nội dung.

## Từ điển phiên âm

- `non-vietnamese-words.plist`, `acronyms.plist`: cùng tên với hai file `non-vietnamese-words.csv` và `acronyms.csv`
  của kho NghiTTS ở trên. Chưa đối chiếu được nội dung từng mục.
- `phien-am-tieng-nhat.plist`: chưa có ghi chép về nguồn.
