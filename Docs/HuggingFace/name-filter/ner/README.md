---
license: apache-2.0
---

# name-filter/ner — model nhận diện tên riêng tiếng Trung

- **Model nền**: [`hfl/rbt4`](https://huggingface.co/hfl/rbt4) (RoBERTa-wwm-ext 4 tầng) của HFL, Yiming Cui và cộng sự,
  giấy phép Apache-2.0 (`LICENSE`). Bài báo: https://arxiv.org/abs/1906.08101, https://arxiv.org/abs/2004.13922
- **Thay đổi của FreeBook**: huấn luyện tiếp cho việc nhận tên người / địa danh / tổ chức, cắt bớt từ vựng, đổi sang
  Core ML và nén trọng số 8 bit (`Scripts/ner_coreml_export.py` trong repo app).
- `ner_golden.json`: câu tự viết để kiểm tra, không trích tác phẩm nào. `src/rbt4p_L2.zip`: trọng số PyTorch sau huấn luyện.
