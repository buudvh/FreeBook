"""Mở rộng bảng "tên Nhật" (format 1, `export_jp_names.py`) bằng các gói Name / VP anime bối cảnh Nhật — lớp A2.

    python extend_jp_names.py <jp_names.json> <thư mục ra> <gói Name ...> [--opencc=<thư mục bảng OpenCC>] [--eval]
                              [--holdout=<gói,...>] [--try=tên,tên]

Ra `<thư mục ra>/jp_names.json` (cùng định dạng 1, `SPEC` của `export_jp_names.py`) + in sha256.

Lớp A2 (2026-12-01, anh Bửu: "bộ đoán tên nhật còn hạn chế nhiều tên chưa đoán được, cần mở rộng thêm"): gói Name của anh
cho truyện / anime bối cảnh Nhật (Naruto, Bleach, Conan, Kimetsu…) có nhiều tên viết đủ "Họ Tên" mà VP chung chưa có.
Học **y như lớp A** (`read_vp` + `learn` của `export_jp_names.py`): mục một từ romaji là hạt giống, mục hai từ được tách ở
chỗ một nửa đã biết khớp một từ ⇒ học nửa còn lại. Khác lớp A ở hạt giống: mọi họ / tên đang có trong bảng cũng góp một
phiếu ⇒ tách được 草冠|宗次郎 khi bảng đã biết 草冠. **Chỉ thêm** mảnh chưa có (nguồn 0 — gói do người dùng chọn, tin như
VP); mảnh đã có giữ nguyên (đã đo "gói ≥ 2 phiếu thì thay cách đọc mecab-ipadic": không đổi tỉ lệ đúng, lại thay nhầm 阿礼
Arei ⇒ Hiroshi, 深海 Fukaumi ⇒ Makoto). Bảng `chars` (lớp C) không đổi.

`--eval`: giữ 10 % mục "Họ Tên" của các gói làm bài thi (không cho học) rồi so bảng gốc với bảng mở rộng — ghép được / đúng
(đúng = hai từ ghép ra trùng hai từ của gói, không kể thứ tự, so ở dạng `norm`). `--holdout=<gói,...>`: thay vì 10 % ngẫu
nhiên, thi trên **cả** các gói đó và chỉ học từ các gói còn lại (đo kiểu "truyện mới chưa có gói").

Đo 2026-12-01 trên 25 gói Name / VP anime của anh Bửu (bảng gốc 0,91 MB ⇒ 1,03 MB, +5.130 mảnh): 10 % giữ lại (134 tên)
đúng trên tổng 41 % ⇒ 50 %; thi cả gói Naruto (227 tên, học từ 20 gói còn lại — gói tổng hợp anime có lẫn tên Naruto) 37 % ⇒
49 %; thi cả gói Conan 46 % ⇒ 48 %; Kamen Rider 26 % ⇒ 27 %; Bleach 56 % ⇒ 56 %. Nghĩa là lợi chủ yếu cho truyện **cùng bộ**
với một gói (fanfic Naruto như truyện Hokage), gần như không lợi cho bộ chưa có gói.
"""
import collections
import hashlib
import json
import os
import random
import sys

sys.stdout.reconfigure(encoding="utf-8")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export_jp_names as base  # noqa: E402


def read_table(path):
    data = json.load(open(path, encoding="utf-8"))
    if data.get("format") != 1:
        sys.exit(f"{path}: cần format 1")
    return data


def table_votes(data):
    """Mỗi họ / tên đang có trong bảng ⇒ một phiếu cho cách đọc của nó (hạt giống thêm cho phép tách)."""
    single = collections.defaultdict(collections.Counter)
    for table in ("surnames", "given"):
        for key, (romaji, _source) in data[table].items():
            single[key][romaji] += 1
    return single


def pseudo_ipadic(data):
    """Phần nguồn mecab-ipadic của bảng, dạng `read_ipadic` (cho `vp_reading_ok`)."""
    out = {"s": {}, "g": {}}
    for table, role in (("surnames", "s"), ("given", "g")):
        for key, (romaji, source) in data[table].items():
            if source == base.SOURCE_DICT:
                out[role][key] = (romaji, 0)
    return out


def read_packs(paths, jp_to_trad, trad_to_simp):
    single = collections.defaultdict(collections.Counter)
    pairs = []
    for path in paths:
        s, p = base.read_vp(path, jp_to_trad, trad_to_simp)
        for key, counter in s.items():
            single[key].update(counter)
        pairs.extend(p)
    # Một tên có ở nhiều gói (Naruto_Name / Names_Naruto) chỉ tính một lần.
    seen, unique = set(), []
    for key, words in pairs:
        if key not in seen:
            seen.add(key)
            unique.append((key, words))
    return single, unique


def extend(data, single, pairs):
    """⇒ (surnames, given, số mảnh thêm)."""
    seeds = table_votes(data)
    for key, counter in single.items():
        seeds[key].update(counter)
    votes, shown, roles = base.learn(seeds, pairs)
    ipadic = pseudo_ipadic(data)
    chars = data["chars"]
    surnames = {k: list(v) for k, v in data["surnames"].items()}
    given = {k: list(v) for k, v in data["given"].items()}
    added = 0
    # Chỉ mảnh có phiếu từ gói (mục một từ / nửa tách được) — mảnh chỉ có phiếu hạt giống của bảng giữ nguyên chỗ cũ.
    from_packs = set(single) | set(roles)
    for key, counter in votes.items():
        if key not in from_packs or not counter or len(key) > data["maxPartLength"]:
            continue
        reading_norm, _ = counter.most_common(1)[0]
        if not base.vp_reading_ok(key, reading_norm, ipadic, chars):
            continue
        spelled = shown[(key, reading_norm)]
        reading = spelled.most_common(1)[0][0] if spelled else reading_norm.capitalize()
        role = roles.get(key) or {}
        as_surname = role.get("s", 0) > 0 or not role
        as_given = role.get("g", 0) > 0 or not role
        for table, wanted in ((surnames, as_surname), (given, as_given)):
            if wanted and key not in table:
                table[key] = [reading, base.SOURCE_VP]
                added += 1
    return surnames, given, added


def score(label, surnames, given, chars, test):
    covered = right = 0
    for key, (r1, r2) in test:
        got = base.compose(key, surnames, given, chars)
        if not got or " " not in got[0]:
            continue
        covered += 1
        a, b = got[0].split(" ", 1)
        right += {base.norm(a), base.norm(b)} == {base.norm(r1), base.norm(r2)}
    pct = lambda a, b: a * 100 // max(1, b)
    print(f"  [{label}] ghép được {covered}/{len(test)} ({pct(covered, len(test))} %) · đúng {right}/{covered} "
          f"({pct(right, covered)} %) · đúng trên tổng {pct(right, len(test))} %")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    options = dict(a[2:].split("=", 1) if "=" in a else (a[2:], "") for a in sys.argv[1:] if a.startswith("--"))
    if len(args) < 3:
        print(__doc__)
        sys.exit(2)
    table_path, out_dir, *packs = args
    if "opencc" in options:
        jp_to_trad, trad_to_simp = base.load_opencc(options["opencc"])
    else:
        jp_to_trad, trad_to_simp = {}, {}
    data = read_table(table_path)
    chars = data["chars"]

    if "eval" in options or "holdout" in options:
        if "holdout" in options:
            held = {os.path.basename(p) for p in options["holdout"].split(",")}
            train_packs = [p for p in packs if os.path.basename(p) not in held]
            test_packs = [p for p in packs if os.path.basename(p) in held]
            single, train = read_packs(train_packs, jp_to_trad, trad_to_simp)
            _, test = read_packs(test_packs, jp_to_trad, trad_to_simp)
            print(f"Thi trên {', '.join(sorted(held))}: {len(test)} tên · học từ {len(train_packs)} gói còn lại")
        else:
            single, pairs = read_packs(packs, jp_to_trad, trad_to_simp)
            random.seed(7)
            shuffled = pairs[:]
            random.shuffle(shuffled)
            cut = len(shuffled) // 10
            test, train = shuffled[:cut], shuffled[cut:]
            print(f"Giữ 10 % làm bài thi: {len(test)} tên · học {len(train)} tên")
        test_keys = {k for k, _ in test}
        single = {k: v for k, v in single.items() if k not in test_keys}
        score("bảng gốc", data["surnames"], data["given"], chars, test)
        surnames, given, added = extend(data, single, train)
        score(f"bảng mở rộng (+{added} mảnh)", surnames, given, chars, test)

    single, pairs = read_packs(packs, jp_to_trad, trad_to_simp)
    surnames, given, added = extend(data, single, pairs)
    payload = {"format": 1, "maxPartLength": data["maxPartLength"],
               "surnames": dict(sorted(surnames.items())), "given": dict(sorted(given.items())),
               "chars": dict(sorted(chars.items()))}
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, "jp_names.json")
    payload_bytes = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(out_path, "wb") as f:
        f.write(payload_bytes)
    print(f"{out_path}: {len(surnames)} họ · {len(given)} tên · {len(chars)} chữ (+{added} mảnh) · "
          f"{len(payload_bytes)} byte · sha256 {hashlib.sha256(payload_bytes).hexdigest()}")
    for word in options.get("try", "").split(","):
        if word:
            print("  ", word, "→", base.compose(word, surnames, given, chars))


if __name__ == "__main__":
    main()
