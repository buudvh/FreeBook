"""Dựng bảng "tên Nhật" cho Lọc name local (công tắc "Ưu tiên tên Nhật") — họ / tên viết bằng chữ Hán ⇒ romaji.

    python export_jp_names.py <VietPhrase.txt> <Noun.name.csv của mecab-ipadic> <thư mục bảng OpenCC> <thư mục ra>
                              [--eval] [--try=tên,tên]

Ra `<thư mục ra>/jp_names.json` (định dạng ở `SPEC` dưới) + in sha256. `--eval` giữ 10 % mục "Họ Tên" của VP làm bài thi
(không cho học) rồi in tỉ lệ ghép được / đúng; `--try` in nghĩa ghép của vài tên.

Ba lớp (plan anh Bửu duyệt 2026-11-28, phương án A + B):
- A — VietPhrase của anh: mục khoá 1–6 chữ Hán có nghĩa trông như romaji. Mục một từ (佐藤 = Sato) là hạt giống; mục hai từ
  (菅野美穗 = Kanno Miho, thứ tự họ / tên lẫn lộn) được tách ở chỗ mà một nửa đã biết khớp một từ ⇒ học nửa còn lại, lặp 4
  vòng, mỗi mảnh lấy cách đọc nhiều phiếu nhất; nửa đứng trước trong chữ Hán là họ, nửa sau là tên.
- B — mecab-ipadic `Noun.name.csv` (NAIST, giấy phép ở `Docs/ThirdParty/mecab-ipadic-COPYING.txt`): họ + tên kèm cách đọc
  katakana và điểm phổ biến (cột 4, nhỏ = phổ biến). Khoá là chữ Nhật ⇒ đổi sang chữ giản thể bằng bảng OpenCC
  (Apache-2.0); cùng khoá lấy cách đọc phổ biến nhất. Cách đọc đổi sang romaji Hepburn không dấu dài (さとう ⇒ Sato).
- C — cách đọc theo từng chữ, học từ chính mecab-ipadic bằng EM (căn chữ Hán ↔ kana, tách chữ đứng đầu / chữ đứng sau):
  để đoán một họ / tên không có trong hai lớp trên (莉野 ⇒ Rino). Trên các họ / tên giữ lại không cho học: đúng hẳn
  khoảng 53 % (họ) và 60 % (tên) ⇒ nghĩa có phần đoán luôn gắn nhãn "đoán".
Mảnh có ở cả VP lẫn mecab-ipadic: VP thắng khi có ≥ 2 phiếu hoặc trùng từ điển; không thì lấy từ điển.
JMnedict đã thử (2026-11-28) rồi bỏ: ghép được nhiều hơn nhưng tỉ lệ đúng giảm (không có độ phổ biến để chọn cách đọc), file
5 MB, và kéo theo nghĩa vụ CC BY-SA.
"""
import collections
import hashlib
import io
import json
import os
import random
import re
import sys
import unicodedata

sys.stdout.reconfigure(encoding="utf-8")

SPEC = """
jp_names.json (format 1):
  maxPartLength   số chữ tối đa của một họ / một tên trong bảng (3)
  surnames        { "<chữ giản thể>": ["<Romaji>", nguồn] }      nguồn: 0 = VietPhrase · 1 = mecab-ipadic
  given           { "<chữ giản thể>": ["<Romaji>", nguồn] }
  chars           { "<một chữ>": ["<đọc khi đứng đầu>", "<đọc khi đứng sau>"] }   chữ thường; "" = không có
Ghép một tên người `w` (đã bóc danh xưng, 2–6 chữ) — hàm `compose` dưới đây là bản tham chiếu cho Swift:
  1. `w` ≤ 3 chữ có trong `given` hoặc `surnames` (tên trước) ⇒ cách đọc đó;
  2. mọi chỗ tách `w = đầu + đuôi` (mỗi nửa 1…3 chữ) mà đầu ∈ `surnames` và đuôi ∈ `given` ⇒ lấy chỗ tách điểm cao nhất:
     đầu dài 2 chữ, rồi ít nguồn 1 hơn, rồi đầu dài hơn ⇒ "Đầu Đuôi";
  3. đầu ∈ `surnames` (dài nhất, ≥ 2 chữ) và đuôi đoán được theo `chars` ⇒ "Đầu Đuôi-đoán";
  4. đuôi ∈ `given` (dài nhất, ≥ 2 chữ) và đầu ≥ 2 chữ đoán được theo `chars` ⇒ "Đầu-đoán Đuôi";
  5. không thì không ghép (giữ cách cũ).
  "đoán" = có nửa lấy từ nguồn 1 hoặc từ `chars`. Đoán theo `chars`: chữ thứ nhất lấy cách đọc đứng đầu, các chữ sau lấy
  cách đọc đứng sau (thiếu thì lấy cách đọc còn lại; chữ không có trong bảng ⇒ không đoán được), nối lại, gộp nguyên âm
  dài (ou → o, oo → o, uu → u), viết hoa chữ đầu.
"""

MAX_PART = 3
HAN = re.compile("^[㐀-䶿一-鿿々ヶ]{1,6}$")
ROMAJI_CHARS = re.compile("^[A-Za-zāīūēōĀĪŪĒŌ'-]+$")
# Âm tiết Hepburn chặt (siết 2026-11-29): không di / du / ti / tu / si / hu / zi / wi / we / yi / ye; phụ âm đôi chỉ khi trùng
# phụ âm của âm tiết sau, chỉ kk / ss / tt / pp, hoặc t trước ch (chặn "Morrison", "Stone").
SYLLABLE = ("(?:(?:ky|gy|ny|hy|by|py|my|ry)[auo]|sh[aiuo]|ch[aiuo]|j[aiuo]|tsu|fu|[kgbpmnr][aiueo]|s[aueo]|z[aueo]"
            "|t[aeo]|d[aeo]|h[aieo]|y[auo]|w[ao]|[aiueo]|n(?![aiueoy]))")
ROMAJI_WORD = re.compile("^(?:(?:([kstp])(?=\\1)|t(?=ch))?" + SYLLABLE + ")+$")
HONORIFICS = {"san", "chan", "kun", "sama", "senpai", "sempai", "sensei", "dono", "hime", "neechan", "niichan", "jousan",
              "kohai", "kouhai", "senpai"}
SOURCE_VP, SOURCE_DICT = 0, 1

KANA = {
    "ア": "a", "イ": "i", "ウ": "u", "エ": "e", "オ": "o", "カ": "ka", "キ": "ki", "ク": "ku", "ケ": "ke", "コ": "ko",
    "サ": "sa", "シ": "shi", "ス": "su", "セ": "se", "ソ": "so", "タ": "ta", "チ": "chi", "ツ": "tsu", "テ": "te", "ト": "to",
    "ナ": "na", "ニ": "ni", "ヌ": "nu", "ネ": "ne", "ノ": "no", "ハ": "ha", "ヒ": "hi", "フ": "fu", "ヘ": "he", "ホ": "ho",
    "マ": "ma", "ミ": "mi", "ム": "mu", "メ": "me", "モ": "mo", "ヤ": "ya", "ユ": "yu", "ヨ": "yo",
    "ラ": "ra", "リ": "ri", "ル": "ru", "レ": "re", "ロ": "ro", "ワ": "wa", "ヰ": "i", "ヱ": "e", "ヲ": "o", "ン": "n",
    "ガ": "ga", "ギ": "gi", "グ": "gu", "ゲ": "ge", "ゴ": "go", "ザ": "za", "ジ": "ji", "ズ": "zu", "ゼ": "ze", "ゾ": "zo",
    "ダ": "da", "ヂ": "ji", "ヅ": "zu", "デ": "de", "ド": "do", "バ": "ba", "ビ": "bi", "ブ": "bu", "ベ": "be", "ボ": "bo",
    "パ": "pa", "ピ": "pi", "プ": "pu", "ペ": "pe", "ポ": "po", "ヴ": "vu",
}
KANA_SMALL = {"ャ": "ya", "ュ": "yu", "ョ": "yo", "ァ": "a", "ィ": "i", "ゥ": "u", "ェ": "e", "ォ": "o"}
KANA_NO_START = set("ャュョァィゥェォーッン")


def kana_pieces_to_romaji(kana):
    """Katakana ⇒ romaji chữ thường, CHƯA gộp nguyên âm dài; ký hiệu lạ / ッ ở cuối ⇒ None."""
    out = []
    i = 0
    while i < len(kana):
        ch = kana[i]
        nxt = kana[i + 1] if i + 1 < len(kana) else ""
        if ch == "ッ":
            follow = KANA.get(nxt)
            if not follow:
                return None
            out.append("t" if follow.startswith("ch") else follow[0])
        elif ch == "ー":
            pass
        elif ch in KANA and nxt in "ャュョ" and nxt and KANA[ch].endswith("i"):
            base = KANA[ch][:-1]
            out.append((base if base in ("sh", "ch", "j") else base + "y") + KANA_SMALL[nxt][1:])
            i += 1
        elif ch in KANA:
            out.append(KANA[ch])
        else:
            return None
        i += 1
    return "".join(out) or None


def collapse(romaji):
    """Gộp nguyên âm dài + viết hoa chữ đầu (cùng phép với Swift)."""
    return romaji.replace("ou", "o").replace("oo", "o").replace("uu", "u").capitalize()


def kana_to_romaji(kana):
    text = kana_pieces_to_romaji(kana)
    return collapse(text) if text else None


def norm(word):
    """Dạng so sánh của một từ romaji: chữ thường, bỏ dấu dài, gộp nguyên âm dài."""
    word = unicodedata.normalize("NFD", word.lower())
    word = "".join(ch for ch in word if unicodedata.category(ch) != "Mn")
    return word.replace("ou", "o").replace("oo", "o").replace("uu", "u").replace("oh", "o").replace("'", "").replace("-", "")


def romaji_words(text):
    words = text.replace("-", " ").split()
    if not words or len(words) > 2 or not text[:1].isupper():
        return None
    if not all(w[:1].isupper() for w in words):
        return None
    if all(ROMAJI_CHARS.match(w) and ROMAJI_WORD.match(norm(w)) and len(w) >= 2 and norm(w) not in HONORIFICS
           for w in words):
        return words
    return None


# ---------------------------------------------------------------- bảng đổi chữ (OpenCC)

def load_opencc(folder):
    def table(name):
        out = {}
        for line in io.open(os.path.join(folder, name), encoding="utf-8"):
            line = line.rstrip("\n")
            if not line or line.startswith("#") or "\t" not in line:
                continue
            key, values = line.split("\t", 1)
            if len(key) == 1:
                out[key] = values.split(" ")[0]
        return out

    return table("JPShinjitaiCharacters.txt"), table("TSCharacters.txt")     # chữ Nhật mới ⇒ phồn thể; phồn thể ⇒ giản thể


def to_simplified(text, jp_to_trad, trad_to_simp):
    """Chữ Nhật / phồn thể ⇒ giản thể. Chữ Nhật mới chỉ đổi khi dạng phồn thể của nó có dạng giản thể (広 → 廣 → 广); không
    thì giữ nguyên (郎 → 郞 không có giản thể riêng ⇒ giữ 郎, là chữ truyện Trung vẫn dùng)."""
    out = []
    for ch in text:
        trad = jp_to_trad.get(ch)
        if trad is not None and trad in trad_to_simp:
            out.append(trad_to_simp[trad])
        else:
            out.append(trad_to_simp.get(ch, ch))
    return "".join(out)


# ---------------------------------------------------------------- lớp A: VietPhrase

def read_vp(path, jp_to_trad, trad_to_simp):
    single = collections.defaultdict(collections.Counter)
    pairs = []
    for line in io.open(path, encoding="utf-8", errors="replace"):
        line = line.rstrip("\n")
        if "=" not in line:
            continue
        key, value = line.split("=", 1)
        if not HAN.match(key):
            continue
        key = to_simplified(key, jp_to_trad, trad_to_simp)      # VP có khoá viết chữ Nhật / phồn thể (長澤, 結子)
        for alt in re.split("[/|;]", value)[:4]:
            words = romaji_words(alt.strip())
            if not words:
                continue
            if len(words) == 1 and len(key) <= MAX_PART and len(words[0]) >= 3:
                single[key][words[0]] += 1
            elif len(words) == 2 and 2 <= len(key) <= 2 * MAX_PART:
                pairs.append((key, tuple(words)))
                break
    return single, pairs


def learn(single, pairs):
    """⇒ (phiếu: mảnh → Counter(norm), cách viết: (mảnh, norm) → Counter, vai: mảnh → Counter("s" / "g"))."""
    shown = collections.defaultdict(collections.Counter)

    def seed():
        votes = collections.defaultdict(collections.Counter)
        for key, counter in single.items():
            for reading, n in counter.items():
                votes[key][norm(reading)] += n
        return votes

    for key, counter in single.items():
        for reading, n in counter.items():
            shown[(key, norm(reading))][reading] += n
    votes = seed()
    roles = collections.defaultdict(collections.Counter)
    for rnd in range(4):
        added = collections.defaultdict(collections.Counter)
        roles = collections.defaultdict(collections.Counter)
        for key, (r1, r2) in pairs:
            best = None
            for i in range(1, len(key)):
                a, b = key[:i], key[i:]
                if len(a) > MAX_PART or len(b) > MAX_PART:
                    continue
                for ra, rb in ((r1, r2), (r2, r1)):
                    score = votes[a].get(norm(ra), 0) + votes[b].get(norm(rb), 0)
                    if score > 0 and (best is None or score > best[0]):
                        best = (score, a, ra, b, rb)
            if best:
                _, a, ra, b, rb = best
                added[a][norm(ra)] += 1
                added[b][norm(rb)] += 1
                roles[a]["s"] += 1
                roles[b]["g"] += 1
                if rnd == 3:
                    shown[(a, norm(ra))][ra] += 1
                    shown[(b, norm(rb))][rb] += 1
        votes = seed()
        for key, counter in added.items():
            votes[key].update(counter)
    return votes, shown, roles


# ---------------------------------------------------------------- lớp B + C: mecab-ipadic

def read_ipadic(path, jp_to_trad, trad_to_simp):
    """⇒ ({"s" | "g": {khoá giản thể: (romaji, điểm)}}, [(khoá, kana, vai)] cho EM)."""
    table = {"s": {}, "g": {}}
    rows = []
    text = open(path, "rb").read().decode("euc_jp", errors="replace")
    for line in text.splitlines():
        cols = line.split(",")
        if len(cols) < 12 or cols[6] != "人名" or cols[7] not in ("姓", "名"):
            continue
        key = to_simplified(cols[0], jp_to_trad, trad_to_simp)
        kana = cols[11]
        if not HAN.match(key) or len(key) > MAX_PART:
            continue
        romaji = kana_to_romaji(kana)
        if not romaji or len(romaji) < 2:
            continue
        role = "s" if cols[7] == "姓" else "g"
        cost = int(cols[3])
        if key not in table[role] or cost < table[role][key][1]:
            table[role][key] = (romaji, cost)
        rows.append((key, kana, role))
    return table, rows


def kana_splits(kana, n):
    """Mọi cách cắt `kana` thành `n` đoạn 1–5 kana; đoạn không mở đầu bằng kana nhỏ / ー / ッ / ン."""
    if not kana or kana[0] in KANA_NO_START:
        return
    if n == 1:
        if len(kana) <= 5:
            yield (kana,)
        return
    for i in range(1, min(5, len(kana) - (n - 1)) + 1):
        for rest in kana_splits(kana[i:], n - 1):
            yield (kana[:i],) + rest


def train_chars(rows, rounds=8):
    """EM căn chữ ↔ kana ⇒ {chữ: [romaji khi đứng đầu, romaji khi đứng sau]} (chữ thường, "" = không có)."""
    prob = {}
    for it in range(rounds):
        counts = collections.defaultdict(lambda: collections.defaultdict(float))
        for key, kana, _ in rows:
            options = list(kana_splits(kana, len(key)))
            if not options:
                continue
            weights = []
            for option in options:
                w = 1.0
                if it > 0:
                    for i, piece in enumerate(option):
                        w *= prob.get((key[i], min(i, 1)), {}).get(piece, 1e-6)
                weights.append(w)
            total = sum(weights)
            if total <= 0:
                continue
            for option, w in zip(options, weights):
                for i, piece in enumerate(option):
                    counts[(key[i], min(i, 1))][piece] += w / total
        prob = {slot: {piece: c / sum(pieces.values()) for piece, c in pieces.items()} for slot, pieces in counts.items()}
    chars = {}
    for (ch, pos), pieces in prob.items():
        for piece, _ in sorted(pieces.items(), key=lambda kv: (-kv[1], kv[0])):
            romaji = kana_pieces_to_romaji(piece)
            if romaji:
                chars.setdefault(ch, ["", ""])[pos] = romaji
                break
    return chars


def guess(word, chars):
    """Đoán cách đọc của một họ / tên theo từng chữ; chữ lạ ⇒ None."""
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


# ---------------------------------------------------------------- gộp + ghép

def vp_reading_ok(key, reading_norm, ipadic, chars):
    """Siết 2026-11-29: cách đọc học từ VP phải là romaji Hepburn, không phải kính ngữ; khoá một chữ còn phải trùng một cách
    đọc của chữ đó (bảng `chars`) hoặc trùng mecab-ipadic."""
    if reading_norm in HONORIFICS or not ROMAJI_WORD.match(reading_norm):
        return False
    if len(key) == 1 and chars is not None:
        own = {norm(x) for x in chars.get(key, ("", "")) if x}
        dict_hits = {norm(e[0]) for e in (ipadic["s"].get(key), ipadic["g"].get(key)) if e}
        return reading_norm in own or reading_norm in dict_hits
    return True


def build_tables(votes, shown, roles, ipadic, use_vp=True, use_dict=True, chars=None):
    surnames, given = {}, {}
    if use_dict:
        for key, (romaji, _) in ipadic["s"].items():
            surnames[key] = [romaji, SOURCE_DICT]
        for key, (romaji, _) in ipadic["g"].items():
            given[key] = [romaji, SOURCE_DICT]
    if use_vp:
        for key, counter in votes.items():
            if not counter or len(key) > MAX_PART:
                continue
            reading_norm, n = counter.most_common(1)[0]
            if not vp_reading_ok(key, reading_norm, ipadic, chars):
                continue
            spelled = shown[(key, reading_norm)]
            reading = spelled.most_common(1)[0][0] if spelled else reading_norm.capitalize()
            role = roles.get(key) or {}
            as_surname = role.get("s", 0) > 0 or not role
            as_given = role.get("g", 0) > 0 or not role
            for table, wanted in ((surnames, as_surname), (given, as_given)):
                if not wanted:
                    continue
                old = table.get(key)
                if old is None or n >= 2 or norm(old[0]) == reading_norm:
                    table[key] = [reading, SOURCE_VP]
    return surnames, given


def compose(word, surnames, given, chars):
    """Bản tham chiếu của phép ghép (xem `SPEC`). ⇒ (nghĩa, đoán?) hoặc None."""
    if len(word) <= MAX_PART:
        whole = given.get(word) or surnames.get(word)
        if whole:
            return whole[0], whole[1] == SOURCE_DICT
    best = None
    for k in range(1, len(word)):
        head, tail = word[:k], word[k:]
        if len(head) > MAX_PART or len(tail) > MAX_PART:
            continue
        a, b = surnames.get(head), given.get(tail)
        if not a or not b:
            continue
        dict_count = (a[1] == SOURCE_DICT) + (b[1] == SOURCE_DICT)
        score = (k == 2, -dict_count, k)
        if best is None or score > best[0]:
            best = (score, a[0] + " " + b[0], dict_count > 0)
    if best:
        return best[1], best[2]
    for k in range(min(MAX_PART, len(word) - 1), 1, -1):
        a = surnames.get(word[:k])
        if a and len(word) - k <= MAX_PART:
            tail = guess(word[k:], chars)
            if tail:
                return a[0] + " " + tail, True
    for k in range(min(MAX_PART, len(word) - 2), 1, -1):
        b = given.get(word[-k:])
        if b and 2 <= len(word) - k <= MAX_PART:
            head = guess(word[:-k], chars)
            if head:
                return head + " " + b[0], True
    return None


def evaluate(label, surnames, given, chars, test):
    covered = right = sure = sure_right = 0
    wrong = []
    for key, (r1, r2) in test:
        got = compose(key, surnames, given, chars)
        if not got or " " not in got[0]:
            continue
        covered += 1
        a, b = got[0].split(" ", 1)
        ok = {norm(a), norm(b)} == {norm(r1), norm(r2)}
        right += ok
        if not got[1]:
            sure += 1
            sure_right += ok
        if not ok and len(wrong) < 8:
            wrong.append(f"{key}: ra {got[0]} · VP {r1} {r2}")
    def pct(a, b):
        return a * 100 // max(1, b)
    print(f"[{label}] ghép được {covered}/{len(test)} ({pct(covered, len(test))} %) · đúng {right}/{covered} ({pct(right, covered)} %)"
          f" · không gắn nhãn đoán {sure}, đúng {sure_right} ({pct(sure_right, sure)} %)")
    if wrong:
        print("   sai mẫu: " + " | ".join(wrong))


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 4:
        print(__doc__)
        sys.exit(2)
    vp_path, ipadic_path, opencc_dir, out_dir = args
    jp_to_trad, trad_to_simp = load_opencc(opencc_dir)
    single, pairs = read_vp(vp_path, jp_to_trad, trad_to_simp)
    ipadic, rows = read_ipadic(ipadic_path, jp_to_trad, trad_to_simp)
    chars = train_chars(rows)
    print(f"VP: {len(single)} mục một từ · {len(pairs)} mục hai từ | mecab-ipadic: {len(ipadic['s'])} họ · {len(ipadic['g'])} tên"
          f" | cách đọc theo chữ: {len(chars)} chữ")
    if "--eval" in sys.argv:
        random.seed(7)
        shuffled = pairs[:]
        random.shuffle(shuffled)
        cut = len(shuffled) // 10
        test, train = shuffled[:cut], shuffled[cut:]
        votes, shown, roles = learn(single, train)
        evaluate("chỉ VP", *build_tables(votes, shown, roles, ipadic, use_dict=False, chars=chars), {}, test)
        evaluate("VP + mecab-ipadic", *build_tables(votes, shown, roles, ipadic, chars=chars), {}, test)
        evaluate("VP + mecab-ipadic + đoán theo chữ", *build_tables(votes, shown, roles, ipadic, chars=chars), chars, test)
    votes, shown, roles = learn(single, pairs)
    surnames, given = build_tables(votes, shown, roles, ipadic, chars=chars)
    payload = {"format": 1, "maxPartLength": MAX_PART,
               "surnames": dict(sorted(surnames.items())), "given": dict(sorted(given.items())),
               "chars": dict(sorted(chars.items()))}
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, "jp_names.json")
    data = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    with open(out_path, "wb") as f:
        f.write(data)
    print(f"{out_path}: {len(surnames)} họ · {len(given)} tên · {len(chars)} chữ · {len(data)} byte · "
          f"sha256 {hashlib.sha256(data).hexdigest()}")
    for arg in sys.argv[1:]:
        if arg.startswith("--try="):
            for word in arg[6:].split(","):
                print("  ", word, "→", compose(word, surnames, given, chars))


if __name__ == "__main__":
    main()
