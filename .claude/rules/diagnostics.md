---
paths:
  - "Sources/Services/Logging/**"
  - "Sources/Services/Diagnostics/**"
  - "**/AppLog*.swift"
  - "**/FileDescriptor*.swift"
  - "**/MainThreadHang*.swift"
  - "**/LogSettings*.swift"
---

# Log và chẩn đoán

## Logging

**Logging**: chỉ `AppLogger.shared.log(...)`. Từ 1.3.948 log lưu bằng **SQLite theo phiên** (`AppLogDatabase` ở `applicationSupportDirectory`, chỉ dùng trên queue của logger; **không** phải `Documents`). `AppLogger.init` **set `isLoggingEnabled = false` mỗi lần khởi chạy** (giữ nguyên ở 1.3.948) — thêm log mà không thấy gì thì là do đây, phải bật lại trong Settings. Ngoại lệ (1.3.517): dòng chứa `❌` (log lỗi) luôn được ghi dù công tắc tắt — log lỗi mới phải có `❌`, dòng thường không được gắn `❌` để lách công tắc; `AppLogger.logAlways` chỉ dành cho chẩn đoán fd (`FileDescriptorCensus`, `FileDescriptorStepProbe`, `FileDescriptorSweeper`). App chạy thật qua LiveContainer trên máy iOS vật lý nên không đính được debugger; log file là kênh duy nhất. Lúc bật log, `MainThreadHangMonitor` (1.3.965) ghi `🐢 [MainHang]` mỗi khi main kẹt ≥ 150 ms (gộp mỗi 10 s, ≥ 500 ms ghi ngay) kèm bối cảnh — tra giật / lag bằng dòng này; màn muốn hiện trong bối cảnh thì gọi `noteScreen(_:visible:)`. Không log secret hay full payload chương. (`AppLogger.log` tự gọi `print` bên trong — luật "không `print`" là không gọi trực tiếp ở nơi khác.)

## Ngoại lệ của công tắc log

Ngoại lệ (1.3.517, yêu cầu người dùng 2026-10-12): (1) **dòng lỗi** — chuỗi chứa `❌` — luôn được `AppLogger.log` ghi dù công tắc tắt, nên log lỗi mới phải đánh dấu `❌` (và không gắn `❌` cho dòng thường để lách công tắc); (2) `AppLogger.logAlways` ghi bất kể công tắc, **chỉ** dành cho chẩn đoán fd: `FileDescriptorCensus` (từ 1.3.520 census còn ghi dòng `[FD] detail` cho nhóm fd vừa tăng và `live=[…]` số `JSExecutor`/`WebViewLoader`/`VisibleWebView` đang sống; handle log đặt `FD_CLOEXEC`), `FileDescriptorStepProbe` (1.3.521: `[FD] step=…`/`[FD] tick …` đo fd trước/sau từng bước của đoạn audio khi app ở nền) và `FileDescriptorSweeper` (1.3.521: `[FD] sweep …` khi tự đóng fd mồ côi — chỉ fd chỉ-đọc, không CLOEXEC, vị trí 0, không phải SQLite, thành đống ≥ 4 và đã thấy ≥ 45 giây; công tắc "Tự dọn file mở thừa" trong màn Ghi log hệ thống) (~1 dòng/chương, handle mở từ lúc khởi động để vẫn ghi được khi tiến trình đã cạn fd); code khác không được dùng nó.

## Cạn file descriptor

**Cạn fd khi chạy Shared App** (LiveContainer): lỗi `Dead10ccFix` của LiveContainer mở lại không đóng mọi file app đang mở, cứ ~2 giây khi app phát âm thanh ở nền (cả file hệ thống) ⇒ sau ~1 giờ hết 10.240 fd, mọi lần mở file hỏng. **Gốc đã sửa ở LiveContainer** (commit `bdc07ed9`, 2026-10-17, #1653 thêm `close(fd)`): có trong bản nightly (2026-12-05), bản ổn định mới nhất 3.8.0 vẫn lỗi ⇒ người dùng gặp lỗi này thì khuyên cập nhật LiveContainer trước. App chữa triệu chứng ở `FileDescriptorSweeper` (đồng hồ 60 s + lúc mở lại app, dọn khẩn khi hết fd; 1.3.1308–1309) — log có `[FD] FAILURE` thì xem bộ dọn trước khi đi tìm chỗ rò trong code; đừng đổi luật nhận fd mồ côi (chỉ-đọc, vị trí 0, không `FD_CLOEXEC`) nếu không đo lại.
