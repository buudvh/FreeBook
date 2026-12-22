"""Đổi model NER tự train (rbt4 cắt từ vựng, PyTorch) sang Core ML và tự kiểm — chạy trên runner macOS của CI.

    python Scripts/ner_coreml_export.py --pack <thư mục gói> --out <thư mục ra>

<gói> = giải nén `rbt4p_L2.zip` (model.safetensors, config.json, tokenizer.json, vocab_keep_ids.json).
Ra, trong <thư mục ra>:
    ner_fp16.mlpackage, ner_int8.mlpackage, ner_pal8.mlpackage, ner_pal6.mlpackage   bốn bản (mlprogram, iOS 17+, chiều dài cố định SEQ)
    ner_golden.json    câu tự viết (KHÔNG có đoạn truyện nào) + id đã đổi + nhãn kỳ vọng — dùng cho phép tự kiểm trong app
    report.json        kích thước + độ khớp từng bản so với PyTorch fp32 (logit lệch lớn nhất, % token cùng nhãn, % câu cùng span)
Tự kiểm rớt (bản fp16 khớp < 99,5 % token) ⇒ thoát mã 1.

Giải mã y như `Docs/Plans/ner-tools/run_ourner.py`: trừ BIAS khỏi logit nhãn O rồi argmax từng token.
Đầu vào model: input_ids int32 [1, SEQ], attention_mask int32 [1, SEQ] (đệm 0 tới SEQ), đầu ra logits [1, SEQ, 7].
"""
import argparse
import copy
import json
import os
import sys

import numpy as np

SEQ = 320
BIAS = 1.0
TYPES = ["PER", "LOC", "ORG"]
TAGS = ["O"] + [f"{p}-{t}" for t in TYPES for p in "BI"]

# Câu tự viết: tên người / địa danh / tổ chức giả, kèm chữ Latin, chữ số, ký tự toàn chiều rộng, ngoặc kép.
SENTENCES = [
    "林风站在青云宗的山门前，望着远处的苍茫大山，心中感慨万千。",
    "沈月朝着天机阁的方向走去，路上遇到了长老陈默。",
    "“你就是叶凡？”赤炎城城主冷冷地看着他，手中的长剑微微颤动。",
    "这一年，北境的雪来得特别早，白鹿书院的学子们纷纷返回了家乡。",
    "苏晴把信交给了黑石商会的掌柜，转身离开了望江镇。",
    "韩立一路向西，穿过了落霞山脉，终于来到了万妖谷的入口。",
    "王大锤和李小明在天海市的一家小饭馆里吃了午饭。",
    "神龙帝国的皇帝下令，命镇南将军赵云川率领三十万大军出征。",
    "他从口袋里掏出一块玉佩，递给了对面的白衣女子。",
    "昆仑虚的掌门玄机子闭关百年，今日终于出关。",
    "“快跑！”萧炎大喊一声，拉着药老的残魂冲出了魔兽森林。",
    "夜幕降临，血月教的教众们聚集在断魂崖下，准备祭祀。",
    "林婉儿笑着说：“这是我们云梦泽的特产，你尝尝。”",
    "东海龙宫的三太子敖丙，今日要迎娶南海公主。",
    "杨过从古墓派出来，一路打听着小龙女的下落，最后到了绝情谷。",
    "他们在第3章里遇到了Tom，后来又在A市见到了Lisa和老王。",
    "２０２４年，唐门弟子唐三在史莱克学院修炼了整整九年。",
    "天剑宗与万兽山庄结成联盟，共同对抗幽冥殿的入侵。",
    "老张头蹲在村口的老槐树下，抽着旱烟，看着远方的官道。",
    "慕容复站在燕子坞的湖边，想起了姑苏城里的往事。",
    "巫妖王的军团越过了艾泽拉斯的边境，向暴风城进发。",
    "公司总裁周明远在会议上宣布，华信集团将收购恒泰科技。",
    "她拿起桌上的茶杯，轻轻抿了一口，没有说话。",
    "太阳升起来了，金色的阳光洒在洛阳城的城墙上。",
    "圣光教会的大主教马库斯，亲自前往北方的冰封要塞巡视。",
    "“师兄，这是什么地方？”小师妹宁岚怯生生地问。",
    "叶孤城和西门吹雪在紫禁之巅约定决战。",
    "九幽魔宗宗主厉天行，三千年前便已名震天下。",
    "他一拳打在墙上，碎石飞溅，整个房间都在颤抖。",
    "雷鸣城的拍卖会上，一枚三品丹药被炒到了十万灵石。",
    "孙悟空翻了个筋斗，转眼就到了花果山水帘洞。",
    "第五百二十一章 归来：楚天歌回到了阔别多年的故乡——清河县。",
    "蓝家的族长蓝擎苍摆了摆手，示意众人退下。",
    "那是一座漂浮在云海之上的巨岛，名为天穹岛，岛上住着羽族。",
    "电话那头传来李娜的声音：“喂，是陈总吗？我是星辰传媒的小李。”",
    "没有人知道，在大陆的最南端，隐藏着一个名叫幽兰谷的神秘宗门。",
    "赵无极冷笑一声，掌心凝聚出一团灼热的火焰。",
    "四大家族之一的欧阳家，近日在京城遭遇了前所未有的危机。",
    "他叹了口气，转身走进了屋里，把门轻轻关上。",
    "ＡＢＣ公司的ＣＥＯ约翰·史密斯飞抵上海浦东机场。",
    "风雪夜归人，孤灯映寒窗，一壶清酒，半卷残书。",
    "雪域高原上的天神殿，是整个西陆最古老的圣地之一。",
    "刘备、关羽、张飞三人在桃园结为异姓兄弟。",
    "炼丹师公会的会长，亲自把请柬送到了药王谷。",
    "海风吹过，带着一丝咸味，渔民们正在码头上补网。",
    "魏无羡吹着笛子，云深不知处的夜色里，传来阵阵幽怨的曲调。",
    "三十年河东，三十年河西，莫欺少年穷。",
]


def synthetic_sentences(n=400, seed=7):
    """Câu ghép tự động từ họ / tên / địa danh / tổ chức giả — chỉ để đo độ khớp số học giữa các bản lượng tử hoá."""
    import random
    r = random.Random(seed)
    sur = list("林沈叶苏韩王李赵萧唐杨魏楚宁白陈周刘孙顾江秦") + ["慕容", "欧阳", "司马", "上官"]
    giv = ["风", "月", "凡", "晴", "立", "默", "云川", "婉儿", "天歌", "无极", "炎", "岚", "三", "过", "孤城", "明远",
           "小明", "子轩", "清寒", "擎苍", "玄机", "雪烟", "百川", "长安"]
    pre = ["青云", "天机", "赤炎", "落霞", "万妖", "白鹿", "黑石", "紫霄", "幽兰", "九幽", "昆仑", "东海", "北境", "望江",
           "清河", "洛阳", "断魂", "血月", "玄冰", "金乌", "碧波", "烈阳", "寒霜", "流云"]
    suf = ["宗", "阁", "城", "山脉", "谷", "书院", "商会", "镇", "帝国", "教会", "学院", "岛", "殿", "庄", "派", "门", "府",
           "洞", "县", "村", "国", "联盟", "公司", "集团", "崖", "森林", "家族", "部落"]
    tpl = [
        "{P}站在{L}的门前，望着远处，心中感慨万千。",
        "{P}朝着{L}的方向走去，路上遇到了{Q}。",
        "“你就是{P}？”{Q}冷冷地看着他，手中的长剑微微颤动。",
        "这一年，{L}的雪来得特别早，{Q}便返回了家乡。",
        "{P}把信交给了{L}的掌柜，转身离开了{M}。",
        "{P}一路向西，穿过了{L}，终于来到了{M}的入口。",
        "{L}与{M}结成联盟，共同对抗{N}的入侵。",
        "他从口袋里掏出一块玉佩，递给了{P}，然后独自去了{L}。",
        "“快跑！”{P}大喊一声，拉着{Q}冲出了{L}。",
        "{L}的首领{P}闭关百年，今日终于出关，{Q}前来拜见。",
        "第{K}章 归来：{P}回到了阔别多年的{L}。",
        "没有人知道，在大陆的最南端，隐藏着一个名叫{L}的神秘势力，{P}正是它的传人。",
        "电话那头传来{P}的声音：“喂，是{Q}吗？我是{L}的人。”",
        "他叹了口气，转身走进了屋里，把门轻轻关上，没有再提{P}的名字。",
        "夜色渐深，{P}与{Q}并肩走过{L}的长街，谁也没有说话。",
    ]

    def person():
        return r.choice(sur) + r.choice(giv)

    def place():
        return r.choice(pre) + r.choice(suf)

    out = []
    for _ in range(n):
        t = r.choice(tpl)
        out.append(t.format(P=person(), Q=person(), L=place(), M=place(), N=place(), K=r.randint(1, 1999)))
    return out


def decode(text, offsets, pred):
    """Y như `Model._decode` của run_ourner.py ⇒ danh sách (bắt đầu, kết thúc, loại) theo ký tự."""
    ch = [0] * len(text)
    for (a, b), p in zip(offsets, pred):
        if a == b:
            continue
        tg = TAGS[p]
        for k in range(a, b):
            if tg == "O":
                ch[k] = 0
            elif k == a:
                ch[k] = int(p)
            else:
                ch[k] = TAGS.index("I-" + tg[2:])
    spans, cur = [], None
    for k, c in enumerate(ch):
        tg = TAGS[c]
        if tg == "O":
            if cur:
                spans.append(tuple(cur))
                cur = None
        elif tg[0] == "B" or cur is None or cur[2] != tg[2:]:
            if cur:
                spans.append(tuple(cur))
            cur = [k, k + 1, tg[2:]]
        else:
            cur[1] = k + 1
    if cur:
        spans.append(tuple(cur))
    return spans


def dir_size(path):
    total = 0
    for root, _, files in os.walk(path):
        for f in files:
            total += os.path.getsize(os.path.join(root, f))
    return total


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--pack", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)

    import coremltools as ct
    import coremltools.optimize.coreml as cto
    import torch
    from tokenizers import Tokenizer
    from transformers import BertForTokenClassification

    print("torch", torch.__version__, "coremltools", ct.__version__, "numpy", np.__version__, flush=True)

    tok = Tokenizer.from_file(os.path.join(args.pack, "tokenizer.json"))
    tok.no_padding()
    tok.enable_truncation(SEQ)
    keep = json.load(open(os.path.join(args.pack, "vocab_keep_ids.json")))
    remap = {old: new for new, old in enumerate(keep)}
    unk = remap[100]

    model = BertForTokenClassification.from_pretrained(args.pack, torch_dtype=torch.float32, attn_implementation="eager").eval()
    print("tham số", sum(p.numel() for p in model.parameters()), "vocab", model.config.vocab_size, flush=True)

    class Wrap(torch.nn.Module):
        def __init__(self, m):
            super().__init__()
            self.m = m

        def forward(self, input_ids, attention_mask):
            return self.m(input_ids=input_ids, attention_mask=attention_mask).logits

    wrap = Wrap(model).eval()

    # Bản để trace Core ML: mặt nạ cộng -1e4 thay vì finfo.min — ở fp16 finfo.min thành -inf và 0 * -inf = NaN
    # (lần chạy CI đầu cho logit toàn NaN). Bản tham chiếu `wrap` giữ nguyên mã gốc của transformers.
    ct_model = copy.deepcopy(model).eval()

    def _ext_mask(mask, input_shape=None, device=None, dtype=None):
        return (1.0 - mask[:, None, None, :].to(torch.float32)) * -10000.0

    ct_model.bert.get_extended_attention_mask = _ext_mask
    ct_wrap = Wrap(ct_model).eval()
    ex_ids = torch.randint(5, 1000, (1, SEQ), dtype=torch.int32)
    ex_mask = torch.ones((1, SEQ), dtype=torch.int32)
    with torch.no_grad():
        traced = torch.jit.trace(ct_wrap, (ex_ids.long(), ex_mask.long()), strict=False)

    mlm = ct.convert(
        traced,
        inputs=[
            ct.TensorType(name="input_ids", shape=(1, SEQ), dtype=np.int32),
            ct.TensorType(name="attention_mask", shape=(1, SEQ), dtype=np.int32),
        ],
        outputs=[ct.TensorType(name="logits")],
        convert_to="mlprogram",
        minimum_deployment_target=ct.target.iOS17,
        compute_precision=ct.precision.FLOAT16,
    )
    fp16_path = os.path.join(args.out, "ner_fp16.mlpackage")
    mlm.save(fp16_path)
    print("fp16", dir_size(fp16_path) // 1024, "KB", flush=True)

    variants = {"fp16": mlm}
    try:
        cfg = cto.OptimizationConfig(global_config=cto.OpLinearQuantizerConfig(
            mode="linear_symmetric", dtype="int8", granularity="per_channel"))
        q8 = cto.linear_quantize_weights(mlm, cfg)
        p = os.path.join(args.out, "ner_int8.mlpackage")
        q8.save(p)
        variants["int8"] = q8
        print("int8", dir_size(p) // 1024, "KB", flush=True)
    except Exception as e:  # noqa: BLE001
        print("int8 lỗi:", repr(e)[:300], flush=True)
    for nb in (8, 6):  # trước iOS 18 chỉ có bảng màu theo cả tensor
        try:
            cfg = cto.OptimizationConfig(global_config=cto.OpPalettizerConfig(mode="kmeans", nbits=nb, granularity="per_tensor"))
            qp = cto.palettize_weights(mlm, cfg)
            p = os.path.join(args.out, f"ner_pal{nb}.mlpackage")
            qp.save(p)
            variants[f"pal{nb}"] = qp
            print(f"pal{nb}", dir_size(p) // 1024, "KB", flush=True)
        except Exception as e:  # noqa: BLE001
            print(f"pal{nb} lỗi:", repr(e)[:300], flush=True)

    # ---- đầu vào câu tự viết ----
    cases = []
    for text in SENTENCES + synthetic_sentences():
        enc = tok.encode(text)
        ids = [remap.get(t, unk) for t in enc.ids]
        cases.append({"text": text, "ids": ids, "offsets": enc.offsets})

    def tags_from_logits(logits, n):
        l = logits[:n].copy()
        l[:, 0] -= BIAS
        return l.argmax(-1)

    def torch_logits(ids):
        n = len(ids)
        a = np.zeros((1, SEQ), np.int64)
        a[0, :n] = ids
        m = np.zeros((1, SEQ), np.int64)
        m[0, :n] = 1
        with torch.no_grad():
            return wrap(torch.from_numpy(a), torch.from_numpy(m)).numpy()[0]

    def coreml_logits(ml, ids):
        n = len(ids)
        a = np.zeros((1, SEQ), np.int32)
        a[0, :n] = ids
        m = np.zeros((1, SEQ), np.int32)
        m[0, :n] = 1
        out = ml.predict({"input_ids": a, "attention_mask": m})
        return np.asarray(out["logits"])[0]

    ref = []
    for c in cases:
        lg = torch_logits(c["ids"])
        n = len(c["ids"])
        tg = tags_from_logits(lg, n)
        ref.append((lg[:n], tg, decode(c["text"], c["offsets"], tg)))

    report = {"seq": SEQ, "bias": BIAS, "variants": {}}
    ok = True
    for name, ml in variants.items():
        max_diff, same_tok, tot_tok, same_span, same_hand = 0.0, 0, 0, 0, 0
        for ci, (c, (rl, rt, rs)) in enumerate(zip(cases, ref)):
            n = len(c["ids"])
            lg = coreml_logits(ml, c["ids"])[:n]
            d = float(np.abs(lg - rl).max())
            max_diff = d if (np.isnan(d) or np.isnan(max_diff)) else max(max_diff, d)
            tg = tags_from_logits(lg, n)
            same_tok += int((tg == rt).sum())
            tot_tok += n
            ok_span = int(decode(c["text"], c["offsets"], tg) == rs)
            same_span += ok_span
            same_hand += ok_span if ci < len(SENTENCES) else 0
        size = dir_size(os.path.join(args.out, f"ner_{name}.mlpackage"))
        rec = {"bytes": size, "max_logit_diff": round(max_diff, 4),
               "token_agree": round(same_tok / tot_tok, 5), "span_agree": f"{same_span}/{len(cases)}", "span_agree_hand": f"{same_hand}/{len(SENTENCES)}"}
        report["variants"][name] = rec
        print(name, json.dumps(rec), flush=True)
        if name == "fp16" and rec["token_agree"] < 0.995:
            ok = False

    spans_total = sum(len(r[2]) for r in ref)
    report["reference_spans"] = spans_total
    print("số span tham chiếu (PyTorch fp32):", spans_total, flush=True)
    if spans_total < 20:
        print("❌ quá ít span tham chiếu — model hoặc trọng số nạp sai", flush=True)
        ok = False

    golden = []
    for c, (_, rt, rs) in list(zip(cases, ref))[:len(SENTENCES)]:
        golden.append({"text": c["text"], "ids": c["ids"], "tags": [int(x) for x in rt],
                       "spans": [[a, b, t] for a, b, t in rs]})
    with open(os.path.join(args.out, "ner_golden.json"), "w", encoding="utf-8") as f:
        json.dump({"seq": SEQ, "bias": BIAS, "tags": TAGS, "cases": golden}, f, ensure_ascii=False)
    with open(os.path.join(args.out, "report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=1)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
