---
license: mit
---

# tts/donglao — model DongLao-TTS v1

- **Tác giả**: DongLaoAI, Copyright (c) 2026 DongLao-TTS contributors, https://github.com/DongLaoAI/donglao-tts
- **Giấy phép**: MIT cho cả mã nguồn, trọng số và giọng có sẵn (`LICENSE`); ghi công bên thứ ba của tác giả ở `NOTICE`

| File | Nguồn | Thay đổi |
|---|---|---|
| `student-q8_0.gguf` | https://huggingface.co/DongLao/DongLao-TTS-v1-q8_0-gguf | không |
| `student-allq8.gguf` | https://huggingface.co/DongLao/DongLao-TTS-v1 | FreeBook lượng tử hoá toàn bộ sang q8 |
| `encoder/` | https://huggingface.co/DongLao/DongLao-TTS-v1-onnx | `encoder.weights` cắt 8 phần, ghép lại là file gốc |
| `coreml/` | https://huggingface.co/DongLao/DongLao-TTS-v1-onnx | FreeBook viết lại graph decoder cho Core ML |
| `voices/*.npy` | 40 giọng có sẵn của `DongLaoAI/donglao-tts` | không. Theo tác giả, đây là giọng tổng hợp, không phải người thật |

Dữ liệu huấn luyện theo tác giả: DongLaoAudio-Vi-5000h (Apache-2.0), DongLaoAudio-Vi-En-2000h (CC BY 4.0) và HiFiTTS-2
của NVIDIA (CC BY 4.0; Langman et al., https://arxiv.org/abs/2506.04152).
