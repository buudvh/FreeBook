---
license: cc-by-nc-4.0
---

# tts/vipocket — model ViPocket-TTS

- **Tác giả**: HoaPham98 (`mahpaoh` trên Hugging Face), Copyright (c) 2026 HoaPham98
- **Giấy phép**: CC BY-NC 4.0, https://creativecommons.org/licenses/by-nc/4.0/ (**chỉ dùng phi thương mại**), toàn văn ở `LICENSE`

| File | Nguồn |
|---|---|
| `vipocket_tts_v2_fp16.onnx` | https://huggingface.co/mahpaoh/ViPocket-TTS-v2, commit `e8e6cc84` |
| `vipocket_tts_v1_fp32.onnx` | https://huggingface.co/mahpaoh/ViPocket-TTS-v1, commit `5f68276d` |

Cả hai file chép nguyên, trùng sha256 với kho gốc.

Theo model card, bản v2 xây trên Matcha-TTS, Vocos (`charactr/vocos-mel-24khz`), sea-g2p và
[vipocket-phonemizer](https://github.com/HoaPham98/vipocket-phonemizer); tiếng huấn luyện sinh bằng VieNeu-TTS-v3-Turbo,
Kokoro-82M, qwen-tts-ngoc-huyen-voice và Seed-VC.
