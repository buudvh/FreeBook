---
paths:
  - "Sources/Resources/data-urls.json"
  - "**/AppData*.swift"
---

# Dữ liệu app tải về

**Dữ liệu tải về của app = một kho Hugging Face** (1.3.1256, anh Bửu 2026-12-10: "chuyển tất cả dữ liệu của app và repo mới này", "sau này lưu dữ liệu mới vào repo này"): mọi dữ liệu app tải khi cần (giọng NghiTTS, VieNeu, từ điển dịch + bộ rule mặc định, model LAC, mô hình đoán tên Latin, bảng tên Nhật) nằm ở `raikiri1498/TangCongCacData` (kho model, công khai, Xet storage; hằng `AppDataRepository`; bản làm việc của anh ở `D:\Study\TangCongCacData`, đẩy bằng `huggingface_hub` / `hf upload` sau khi anh tự `hf auth login`). Bố cục theo chức năng: `tts/nghitts/`, `tts/vieneu/`, `translate/`, `name-filter/` `tts/music/` (README của kho). **Dữ liệu mới chỉ thêm vào kho này**, đúng thư mục chức năng; chỗ ghim commit thì ghim commit của kho này kèm sha256 + kích thước. Ba kho cũ (`raikiri1498/nghitts`, `raikiri1498/VieNeu-TTS`, `datasets/raikiri1498/vietpharse`) giữ nguyên cho bản app đã cài — đừng sửa / xoá. CI `vieneu-nano-static.yml` đẩy vào `tts/vieneu/nano-static/` bằng Trusted Publisher đã thêm trên kho. **Ghi công** (anh Bửu 2026-12-27): dữ liệu mới lấy của người khác ⇒ ghi tác giả, nguồn, giấy phép ở mục Ghi công của `README.md` và ở `Docs/HuggingFace/` (cùng cây thư mục với kho; workflow trên với `target=background-music` đăng lên), không tìm ra nguồn thì ghi rõ là chưa xác định. Dữ liệu đóng trong IPA (vtts, espeak, danh sách lọc name…) chỉ chuyển lên kho khi anh yêu cầu.

**URL dữ liệu quản lý bằng một file json chính** (anh Bửu 2026-12-21): mọi URL/revision/SHA/dung lượng dữ liệu **trong app** (TTS offline Nghi/VieNeu/vtts/ViPocket/DongLao, dịch, lọc tên, cập nhật app) nằm ở `Sources/Resources/data-urls.json`, code đọc qua `AppDataManifest`/`AppDataRepository`. **Thêm dữ liệu data sau này thì thêm vào file json chính đó, không thêm URL/revision/SHA trực tiếp trong code.** Ext cài ngoài không nằm trong file này.

**Google Cloud TTS đã gỡ** (1.3.1220, anh Bửu: "giúp tôi gỡ google tts"): không còn trình đọc `google`, `GOOGLE_CLOUD_TTS_API_KEY` không còn trong `project.yml` / workflow. Máy đang chọn Google ⇒ về vtts (từ 1.3.1260, trước là Siri; cũng là trình đọc mặc định khi chưa chọn — `tts.md`), khoá cũ dọn ở `GoogleTTSRetirement` (gọi đầu `TTSManager.init`) — đừng thêm lại. `GOOGLE_DRIVE_CLIENT_ID` vẫn đi GitHub secret → build setting → `Info.plist` (+ `plutil` vào IPA).
