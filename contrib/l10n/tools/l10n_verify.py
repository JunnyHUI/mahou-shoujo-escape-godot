"""Independently verify the l10n dictionaries against the harvested source strings.

Usage:
    python l10n_verify.py [--loc DIR] [--src FILE]

Defaults: --loc is ../data relative to this script, --src is
<loc>/strings_0.3.18-online.tsv.
"""
import argparse
import os
import re

_HERE = os.path.dirname(os.path.abspath(__file__))
_ap = argparse.ArgumentParser(description="Verify zh-en.tsv / zh-ja.tsv against the harvested strings.")
_ap.add_argument("--loc", default=os.path.join(_HERE, os.pardir, "data"),
                 help="directory holding zh-en.tsv, zh-ja.tsv, terms.tsv (default: ../data)")
_ap.add_argument("--src", default=None,
                 help="harvested source list (default: <loc>/strings_0.3.18-online.tsv)")
_ARGS = _ap.parse_args()

LOC = os.path.abspath(_ARGS.loc)
SRC = os.path.abspath(_ARGS.src) if _ARGS.src else os.path.join(LOC, "strings_0.3.18-online.tsv")
PLACE = re.compile(r"%[-+0-9.]*[dsf]|%%")


def read_lines(p):
    raw = open(p, "rb").read()
    bom = raw[:3] == b"\xef\xbb\xbf"
    txt = raw.decode("utf-8-sig")
    return txt.split("\n"), bom, raw


src_lines, _, _ = read_lines(SRC)
src = []
for ln in src_lines[1:]:   # 第一行是表头 count/len/files/source/text，跳过
    if not ln.strip():
        continue
    parts = ln.split("\t")
    if len(parts) >= 5:
        src.append(parts[4])
print("源清单: %d 条中文串" % len(src))

for name in ("zh-en.tsv", "zh-ja.tsv"):
    p = os.path.join(LOC, name)
    if not os.path.exists(p):
        print("=== %s ✗ 不存在" % name)
        continue
    lines, bom, raw = read_lines(p)
    body = [l for l in lines if l.strip() != ""]
    header = body[0] if body else ""
    rows = body[1:]
    print("=== %s" % name)
    print("   BOM: %s（应 False）｜总行 %d（含表头）｜数据行 %d（应 %d）"
          % (bom, len(body), len(rows), len(src)))
    print("   表头: %r" % header)
    bad_cols = sum(1 for r in rows if len(r.split("\t")) < 2)
    print("   列数不足的行: %d（应 0）" % bad_cols)
    # zh 列逐行比对
    mism = []
    for i, r in enumerate(rows):
        zh = r.split("\t")[0]
        if i < len(src) and zh != src[i]:
            mism.append((i, zh, src[i]))
    print("   zh 列与源不一致: %d 处（应 0）" % len(mism))
    for i, a, b in mism[:5]:
        print("     行%d 词表=%r 源=%r" % (i + 1, a[:30], b[:30]))
    # 占位符 multiset 比对
    ph_bad = []
    for i, r in enumerate(rows):
        cols = r.split("\t")
        if len(cols) < 2:
            continue
        zh, en = cols[0], cols[1]
        if sorted(PLACE.findall(zh)) != sorted(PLACE.findall(en)):
            ph_bad.append((i, zh, en))
    print("   占位符不一致: %d 处（应 0）" % len(ph_bad))
    for i, a, b in ph_bad[:5]:
        print("     行%d %r -> %r" % (i + 1, a[:34], b[:34]))
    # 空译文
    empty = [i for i, r in enumerate(rows) if len(r.split("\t")) > 1 and r.split("\t")[1].strip() == ""]
    print("   空译文: %d 处" % len(empty))
    # 样本
    print("   样本:")
    for i in (0, 1, 5):
        if i < len(rows):
            c = rows[i].split("\t")
            print("     %r → %r" % (c[0][:26], c[1][:60] if len(c) > 1 else ""))

p = os.path.join(LOC, "terms.tsv")
if os.path.exists(p):
    lines, bom, _ = read_lines(p)
    body = [l for l in lines if l.strip()]
    print("=== terms.tsv  行 %d（含表头）BOM:%s" % (len(body), bom))
    for l in body[:8]:
        print("   " + l.replace("\t", "  |  "))
