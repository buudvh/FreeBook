"""Bản tham chiếu của nút **[Nhật]** (màn Sửa từ / panel Dịch — `LocalNameFilterPhonetic.japanese` +
`LocalNameFilterJapaneseGuess`) và công cụ sinh bảng dạng chữ cho Swift.

    python jp_phonetic_button.py <jp_names.json> <thư mục bảng OpenCC> <VietPhrase.txt> [--swift] [--eval=<Names.txt>]
                                 [--try=tên,tên]

- `<jp_names.json>`: bảng tên Nhật app đang ghim (`LocalNameFilterJapaneseNamesStore`, file `name-filter/
  NameFilterJapaneseNames.json` của kho dữ liệu app — bản 2026-12-01 sha256 25b0d50c…).
- `<thư mục bảng OpenCC>`: `JPShinjitaiCharacters.txt`, `TSCharacters.txt` (như `export_jp_names.py`).
- `<VietPhrase.txt>`: chỉ để đếm tần suất chữ trong chữ Trung (chọn bí danh chữ Trung ⇒ dạng Nhật, dưới).
- `--swift`: in hai chuỗi `fold` / `alias` cho `LocalNameFilterJapaneseCharForms.swift`.
- `--eval=<Names.txt>`: đo nút cũ / mới trên mục `chữ Hán = Romaji` (âm tiết Hepburn) của một file Name — tách tên đầy đủ
  (hai từ) chưa có nguyên khoá trong bảng, một từ chưa có trong bảng, và mục đã có.

Đợt 1.3.1306 (anh Bửu 2026-12-14: "Đoán nghĩa nhật còn nhiều từ đoán ko đúng ko đc", tự sửa tự duyệt) — chỉ đổi **đường
nút**, phép ghép `compose` của bộ lọc (`jp_compose` / `SPEC`) giữ nguyên:

1. **Dạng chữ** (`forms`): bảng lưu khoá theo `to_simplified` của `export_jp_names.py` ⇒ (a) chữ phồn thể / chữ Nhật
   (愛, 納, 塚, 沢…) phải **gấp** về dạng khoá (`fold`) mới tra được; (b) chữ Nhật mà dạng phồn thể không có giản thể riêng
   được giữ dạng Nhật (徳 恵 黒 歩 蔵 穂…), trong khi truyện Trung viết 德 惠 黑 步 藏 穗 ⇒ **bí danh** chữ Trung ⇒ dạng Nhật
   (`alias`: cặp OpenCC JPShinjitai mà chữ Trung gặp nhiều hơn chữ Nhật trong VietPhrase, cộng vài cặp OpenCC không có:
   户戸 姬姫 渊渕 龙竜 岛嶋 富冨 岚嵐). Tra theo thứ tự: nguyên chữ ⇒ đã gấp ⇒ đã gấp + bí danh.
2. **Chữ phiên âm** (`KANA_CHARS`): chữ truyện Trung dùng để phiên kana / tên ngoại (卡 ka, 玛 ma, 娜 na, 斯 su…) không có
   cách đọc kiểu Nhật trong `chars` ⇒ trước "không phiên được". Chỉ dùng khi đoán theo chữ Hán hỏng (có chữ thiếu cách
   đọc): 卡卡西 ⇒ Kakashi, 阿斯玛 ⇒ Asuma, 雷姆 ⇒ Remu.
3. **Tách họ / tên khi đoán** (`core`): phép ghép không ra ⇒ thử mọi chỗ tách họ | tên (mỗi nửa ≤ `maxPartLength`), nửa
   nào có trong bảng thì lấy, không thì đoán theo chữ / phiên âm. Nhận chỗ tách khi có nửa ≥ 2 chữ trong bảng, hoặc tên
   ≥ 4 chữ đọc được trọn bằng chữ Hán; tên 3 chữ chỉ tách khi họ 2 chữ có trong bảng (美智子 không thành "Mi Tomoko");
   đọc được trọn bằng chữ phiên âm thì giữ một từ trừ khi cả hai nửa có trong bảng. Điểm: (số nửa ≥ 2 chữ có trong bảng,
   họ 2 chữ > 3 chữ > 1 chữ, số nửa có trong bảng). Cả từ không đọc được trọn (chữ Hán lẫn chữ phiên âm) mà không chỗ
   tách nào qua luật trên ⇒ lấy chỗ tách điểm cao nhất mà hai nửa đọc được (thà ra hai từ còn hơn "không phiên được"). Trước đó tên không ghép được thành một từ dính
   (佐天泪子 ⇒ "Satenruiko", giờ "Saten Ruiko").

Đo 2026-12-14 trên Names.txt của anh Bửu (3.940 mục Hepburn): tên đầy đủ chưa có trong bảng (1.884) đúng 65,8 % ⇒ 67,9 %,
không phiên được 170 ⇒ 111; một từ chưa có trong bảng (662, phần lớn tên Tây) 0,8 % ⇒ 16,2 %, không phiên được 332 ⇒ 73;
mục đã có trong bảng 97,7 % ⇒ 97,7 %; không mục nào đang đúng thành sai.
"""
import collections
import json
import os
import re
import sys

sys.stdout.reconfigure(encoding="utf-8")

SOURCE_DICT = 1
HONORIFICS = [("前辈", "senpai"), ("老师", "sensei"), ("君", "kun"), ("桑", "san"), ("样", "sama"), ("様", "sama"),
              ("殿", "dono"), ("酱", "chan")]
SEPARATORS = "[·.• 　]"
HEPBURN_WORD = re.compile("^[A-ZĀĪŪĒŌ][a-zāīūēō]+$")

# Chữ Trung ⇒ dạng Nhật làm khoá mà OpenCC JPShinjitai không có.
MANUAL_ALIAS = {"户": "戸", "姬": "姫", "渊": "渕", "龙": "竜", "岛": "嶋", "富": "冨", "岚": "嵐"}

# Chữ phiên kana / tên ngoại ⇒ âm tiết (bảng tay, một cách đọc mỗi chữ).
KANA_GROUPS = {
    "a": "阿亚啊", "i": "伊", "u": "乌", "e": "艾埃耶", "o": "奥欧", "ai": "爱", "an": "安", "in": "因",
    "ka": "卡咖嘉佳", "ki": "基琪其", "ku": "库酷克", "ke": "肯", "ko": "科柯寇", "kai": "凯",
    "ga": "嘎伽", "gi": "吉", "gu": "格古", "go": "戈哥",
    "sa": "萨沙莎撒", "shi": "西诗史", "su": "斯丝苏", "se": "塞瑟", "so": "索", "sai": "赛", "san": "桑",
    "za": "扎札", "ji": "济", "zu": "兹祖", "ze": "泽",
    "ta": "塔", "chi": "契蒂", "tsu": "茨", "te": "帖", "to": "托特", "tai": "泰", "ton": "顿",
    "da": "达妲", "de": "迪", "do": "多朵德", "dai": "戴黛", "dan": "丹",
    "na": "纳娜那奈", "ni": "尼妮", "nu": "努奴", "ne": "内涅", "no": "诺",
    "ha": "哈", "hi": "希", "fu": "夫弗芙", "fi": "菲", "he": "赫", "ho": "霍",
    "ba": "巴芭吧", "bi": "比碧毕维薇", "bu": "布卜", "be": "贝", "bo": "波博",
    "pa": "帕派", "pi": "皮匹", "pu": "普", "pe": "佩", "po": "坡珀",
    "ma": "玛马", "mi": "米咪蜜", "mu": "姆穆", "me": "梅", "mo": "莫摩", "man": "曼", "mon": "蒙门",
    "ya": "雅娅", "yu": "尤优", "yo": "约",
    "ra": "拉菈啦", "ri": "里莉丽利", "ru": "鲁露卢璐尔", "re": "雷蕾勒列", "ro": "罗洛萝", "rin": "琳", "ran": "兰",
    "wa": "瓦娃哇", "wo": "沃", "n": "恩",
    "sha": "夏", "shu": "修", "sho": "肖", "cha": "查恰", "jo": "乔", "ryu": "琉", "kyu": "丘",
}
KANA_CHARS = {}
for _syllable, _chars in KANA_GROUPS.items():
    for _ch in _chars:
        assert _ch not in KANA_CHARS, _ch
        KANA_CHARS[_ch] = _syllable


def read_opencc(folder, name):
    table = {}
    for line in open(os.path.join(folder, name), encoding="utf-8"):
        if line.startswith("#") or "\t" not in line:
            continue
        key, value = line.rstrip("\n").split("\t")
        table[key] = value.split()[0]
    return table


def to_simplified_char(ch, jp_to_trad, trad_to_simp):
    """= `to_simplified` của `export_jp_names.py` cho một chữ."""
    trad = jp_to_trad.get(ch)
    if trad is not None and trad in trad_to_simp:
        return trad_to_simp[trad]
    return trad_to_simp.get(ch, ch)


def build_forms(jp, jp_to_trad, trad_to_simp, vp_freq):
    """⇒ (fold, alias): chỉ giữ cặp có đích là chữ có mặt trong khoá / `chars` của bảng."""
    key_chars = collections.Counter()
    for part in ("surnames", "given"):
        for key in jp[part]:
            key_chars.update(key)
    key_chars.update(jp["chars"].keys())
    fold = {}
    for ch in set(jp_to_trad) | set(trad_to_simp) | set(jp_to_trad.values()):
        target = to_simplified_char(ch, jp_to_trad, trad_to_simp)
        if target != ch and target in key_chars:
            fold[ch] = target
    alias = {}
    for japanese, trad in jp_to_trad.items():
        if japanese == trad or trad in trad_to_simp or to_simplified_char(japanese, jp_to_trad, trad_to_simp) != japanese:
            continue
        if key_chars[japanese] > 0 and vp_freq[trad] > vp_freq[japanese]:
            alias[trad] = japanese
    for chinese, japanese in MANUAL_ALIAS.items():
        if key_chars[japanese] > 0:
            alias.setdefault(chinese, japanese)
    return fold, alias


def collapse(romaji):
    return romaji.replace("ou", "o").replace("oo", "o").replace("uu", "u").capitalize()


def jp_guess(word, chars):
    out = []
    for i, ch in enumerate(word):
        readings = chars.get(ch)
        if not readings:
            return None
        pos = min(i, 1)
        piece = readings[pos] or readings[1 - pos]
        if not piece:
            return None
        out.append(piece)
    return collapse("".join(out))


def jp_compose(word, jp, allow_single):
    """= `jp_compose` của `name_meaning.py` (không có `learned`) — phép ghép của bộ lọc, nút dùng lại nguyên vẹn."""
    surnames, given, chars, maxp = jp["surnames"], jp["given"], jp["chars"], jp["maxPartLength"]
    if not (1 if allow_single else 2) <= len(word) <= 6:
        return None
    if len(word) <= maxp:
        whole = given.get(word) or surnames.get(word)
        if whole:
            return whole[0]
    best = None
    for k in range(1, len(word)):
        head, tail = word[:k], word[k:]
        if len(head) > maxp or len(tail) > maxp:
            continue
        a, b = surnames.get(head), given.get(tail)
        if not a or not b:
            continue
        dict_count = (a[1] == SOURCE_DICT) + (b[1] == SOURCE_DICT)
        score = (k == 2, -dict_count, k)
        if best is None or score > best[0]:
            best = (score, a[0] + " " + b[0])
    if best:
        return best[1]
    for k in range(min(maxp, len(word) - 1), 1, -1):
        a = surnames.get(word[:k])
        if a and len(word) - k <= maxp:
            tail = jp_guess(word[k:], chars)
            if tail:
                return a[0] + " " + tail
    for k in range(min(maxp, len(word) - 2), 1, -1):
        b = given.get(word[-k:])
        if b and 2 <= len(word) - k <= maxp:
            head = jp_guess(word[:-k], chars)
            if head:
                return head + " " + b[0]
    return None


def old_button(text, jp):
    """Nút [Nhật] trước 1.3.1306 (đo so sánh)."""
    pieces = [p for p in re.split(SEPARATORS, text.strip()) if p]
    if not pieces:
        return None
    outs = []
    for piece in pieces:
        reading = None
        for word, romaji in HONORIFICS:
            if len(piece) > len(word) and piece.endswith(word):
                core = piece[:-len(word)]
                inner = jp_compose(core, jp, True) or jp_guess(core, jp["chars"])
                if inner:
                    reading = inner + "-" + romaji
                break
        if reading is None:
            reading = jp_compose(piece, jp, True) or jp_guess(piece, jp["chars"])
        if reading is None:
            return None
        outs.append(reading)
    return " ".join(outs)


class Guess:
    """= `LocalNameFilterJapaneseGuess` (Swift)."""

    def __init__(self, jp, fold, alias):
        self.jp, self.fold, self.alias = jp, fold, alias
        self.surnames, self.given, self.chars, self.maxp = jp["surnames"], jp["given"], jp["chars"], jp["maxPartLength"]

    def forms(self, word):
        out = [word]
        folded = "".join(self.fold.get(ch, ch) for ch in word)
        aliased = "".join(self.alias.get(ch, ch) for ch in folded)
        for form in (folded, aliased):
            if form not in out:
                out.append(form)
        return out

    def lookup(self, table, word):
        for form in self.forms(word):
            entry = table.get(form)
            if entry:
                return entry
        return None

    def readings(self, ch):
        for form in self.forms(ch):
            readings = self.chars.get(form)
            if readings:
                return readings
        return None

    def kanji_guess(self, word):
        out = []
        for i, ch in enumerate(word):
            readings = self.readings(ch)
            if not readings:
                return None
            pos = min(i, 1)
            piece = readings[pos] or readings[1 - pos]
            if not piece:
                return None
            out.append(piece)
        return collapse("".join(out))

    @staticmethod
    def kana_guess(word):
        out = []
        for ch in word:
            syllable = KANA_CHARS.get(ch)
            if syllable is None:
                return None
            out.append(syllable)
        return "".join(out).capitalize()

    def part(self, word, table):
        """(romaji, cách): "known" | "kanji" | "kana"."""
        entry = self.lookup(table, word)
        if entry:
            return entry[0], "known"
        guess = self.kanji_guess(word)
        if guess:
            return guess, "kanji"
        guess = self.kana_guess(word)
        if guess:
            return guess, "kana"
        return None

    def core(self, word):
        for form in self.forms(word):
            composed = jp_compose(form, self.jp, True)
            if composed:
                return composed
        n = len(word)
        kanji = self.kanji_guess(word)
        whole_kana = self.kana_guess(word) if kanji is None else None
        if n >= 3:
            best = relaxed = None
            for k in range(1, n):
                head, tail = word[:k], word[k:]
                if len(head) > self.maxp or len(tail) > self.maxp:
                    continue
                hp, tp = self.part(head, self.surnames), self.part(tail, self.given)
                if not hp or not tp:
                    continue
                strong = (hp[1] == "known" and len(head) >= 2) + (tp[1] == "known" and len(tail) >= 2)
                weak = (hp[1] == "known") + (tp[1] == "known")
                all_kanji = hp[1] != "kana" and tp[1] != "kana"
                score = (strong, {2: 3, 3: 2, 1: 1}.get(k, 0), weak)
                if relaxed is None or score > relaxed[0]:
                    relaxed = (score, hp[0] + " " + tp[0])
                if strong == 0 and not (n >= 4 and all_kanji):
                    continue
                if whole_kana and strong < 2:
                    continue
                if n == 3 and not (hp[1] == "known" and len(head) == 2):
                    continue
                if best is None or score > best[0]:
                    best = (score, hp[0] + " " + tp[0])
            if best:
                return best[1]
            if relaxed and kanji is None and whole_kana is None:
                return relaxed[1]
        return kanji or whole_kana

    def button(self, text):
        pieces = [p for p in re.split(SEPARATORS, text.strip()) if p]
        if not pieces:
            return None
        outs = []
        for piece in pieces:
            reading = None
            for word, romaji in HONORIFICS:
                if len(piece) > len(word) and piece.endswith(word):
                    inner = self.core(piece[:-len(word)])
                    if inner:
                        reading = inner + "-" + romaji
                    break
            if reading is None:
                reading = self.core(piece)
            if reading is None:
                return None
            outs.append(reading)
        return " ".join(outs)


def hepburn_entries(path, syllable_word):
    def norm(text):
        plain = text.lower().translate(str.maketrans("āīūēō", "aiueo"))
        return plain.replace("ou", "o").replace("oo", "o").replace("uu", "u")

    tests, seen = [], set()
    for line in open(path, encoding="utf-8-sig", errors="replace"):
        line = line.rstrip("\r\n")
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        if not re.match("^[㐀-鿿]+$", key) or key in seen:
            continue
        alt = re.split("[/|;]", value)[0].strip()
        words = alt.split()
        if not words or len(words) > 3 or not all(HEPBURN_WORD.match(w) for w in words):
            continue
        if not all(syllable_word.match(norm(w)) for w in words):
            continue
        seen.add(key)
        tests.append((key, alt))
    return tests, norm


def evaluate(jp, guess, names_path):
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import export_jp_names as base

    tests, norm = hepburn_entries(names_path, base.ROMAJI_WORD)

    def verdict(out, alt):
        if out is None:
            return "none"
        a, b = norm(out).replace("-", " ").split(), norm(alt).split()
        return "ok" if a == b or sorted(a) == sorted(b) else "wrong"

    in_table = lambda k: k in jp["given"] or k in jp["surnames"]  # noqa: E731
    groups = {
        "tên đầy đủ chưa có": [t for t in tests if len(t[1].split()) == 2 and not in_table(t[0])],
        "một từ chưa có": [t for t in tests if len(t[1].split()) == 1 and not in_table(t[0])],
        "đã có trong bảng": [t for t in tests if in_table(t[0])],
    }
    regressions = 0
    for label, group in groups.items():
        for name, fn in (("cũ", lambda k: old_button(k, jp)), ("mới", guess.button)):
            counts = collections.Counter(verdict(fn(k), alt) for k, alt in group)
            print(f"{label} · {name}: {len(group)} mục, đúng {counts['ok']} ({100 * counts['ok'] / len(group):.1f} %), "
                  f"sai {counts['wrong']}, không phiên được {counts['none']}")
        regressions += sum(1 for k, alt in group
                           if verdict(old_button(k, jp), alt) == "ok" and verdict(guess.button(k), alt) != "ok")
    print("đang đúng thành sai:", regressions)


def swift_literal(pairs):
    flat = "".join(k + v for k, v in sorted(pairs.items()))
    return [flat[i:i + 96] for i in range(0, len(flat), 96)]


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 3:
        sys.exit(__doc__)
    jp = json.load(open(args[0], encoding="utf-8"))
    jp_to_trad = read_opencc(args[1], "JPShinjitaiCharacters.txt")
    trad_to_simp = read_opencc(args[1], "TSCharacters.txt")
    vp_freq = collections.Counter()
    for line in open(args[2], encoding="utf-8-sig", errors="replace"):
        vp_freq.update(line.split("=", 1)[0])
    fold, alias = build_forms(jp, jp_to_trad, trad_to_simp, vp_freq)
    print(f"fold {len(fold)} cặp · alias {len(alias)} cặp")
    guess = Guess(jp, fold, alias)
    for arg in sys.argv[1:]:
        if arg == "--swift":
            for label, pairs in (("fold", fold), ("alias", alias)):
                print(f"--- {label}")
                for chunk in swift_literal(pairs):
                    print(chunk)
        elif arg.startswith("--eval="):
            evaluate(jp, guess, arg.split("=", 1)[1])
        elif arg.startswith("--try="):
            for name in arg.split("=", 1)[1].split(","):
                print(name, "⇒", old_button(name, jp), "→", guess.button(name))


if __name__ == "__main__":
    main()
