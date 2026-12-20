"""Extract fonts from the game exe and test CJK/JP glyph coverage (for the localization pack).

Usage:
    python l10n_font_check.py --exe "D:\\path\\game.exe" [--out DIR]

Defaults: --out is ../data/fonts relative to this script.
"""
import argparse
import os
import re
import struct

_HERE = os.path.dirname(os.path.abspath(__file__))
_ap = argparse.ArgumentParser(description="Extract embedded fonts and check CJK/JP glyph coverage.")
_ap.add_argument("--exe", required=True, help="game executable to scan")
_ap.add_argument("--out", default=os.path.join(_HERE, os.pardir, "data", "fonts"),
                 help="directory to write extracted font data (default: ../data/fonts)")
_ARGS = _ap.parse_args()

EXE = os.path.abspath(_ARGS.exe)
OUT = os.path.abspath(_ARGS.out)
TEST = "中文拘束警戒あいうアイウ漢字日本語"
CJK_FONT_RE = re.compile(r"(font|\.ttf|\.otf|\.woff|\.woff2|\.fnt)", re.I)


def pad4(n):
    return (4 - n % 4) % 4


def walk(path):
    size = os.path.getsize(path)
    with open(path, "rb") as f:
        f.seek(size - 12)
        field = struct.unpack("<Q", f.read(8))[0]
    pck = size - (field + 12)
    with open(path, "rb") as f:
        f.seek(pck + 24)
        fb = struct.unpack("<Q", f.read(8))[0]
    data = pck + fb

    def rd(f, p):
        f.seek(p)
        head = f.read(4)
        if len(head) < 4:
            return None
        plen, = struct.unpack("<I", head)
        if plen < 4 or plen > 1024 or plen % 4:
            return None
        raw = f.read(plen)
        z = raw.find(b"\x00")
        content, pad = (raw, b"") if z < 0 else (raw[:z], raw[z:])
        if not content or any(pad) or len(pad) != pad4(len(content)):
            return None
        if not all(32 <= c < 127 for c in content):
            return None
        rest = f.read(36)
        if len(rest) < 36:
            return None
        ofs, s = struct.unpack("<QQ", rest[:16])
        return {"path": content.decode(), "offset": ofs, "size": s, "start": p, "end": p + 40 + plen}

    ent = {}
    with open(path, "rb") as f:
        last = None
        for cand in range(size - 12 - 4096, size - 12):
            e = rd(f, cand)
            if e and e["end"] == size - 12:
                last = e
                break
        if last is None:
            return {}, 0
        ent[last["path"]] = last
        cur = last
        while True:
            prev = None
            for cand in range(max(0, cur["start"] - 4096), cur["start"]):
                e = rd(f, cand)
                if e and e["end"] == cur["start"]:
                    prev = e
                    break
            if not prev:
                break
            ent[prev["path"]] = prev
            cur = prev
    return ent, data


def cmap_chars(font_bytes, want):
    """Minimal TTF/OTF cmap parser: return the subset of `want` that the font maps."""
    try:
        num_tables = struct.unpack(">H", font_bytes[4:6])[0]
        tables = {}
        for i in range(num_tables):
            off = 12 + i * 16
            tag = font_bytes[off:off + 4].decode("latin-1")
            toff, tlen = struct.unpack(">II", font_bytes[off + 8:off + 16])
            tables[tag] = (toff, tlen)
        if "cmap" not in tables:
            return set(), "no cmap"
        co, _ = tables["cmap"]
        n = struct.unpack(">H", font_bytes[co + 2:co + 4])[0]
        best = None
        for i in range(n):
            pid, eid, off = struct.unpack(">HHI", font_bytes[co + 4 + i * 8:co + 12 + i * 8])
            fmt = struct.unpack(">H", font_bytes[co + off:co + off + 2])[0]
            if fmt in (4, 12) and (pid, eid) in ((3, 1), (3, 10), (0, 3), (0, 4), (0, 6)):
                best = (co + off, fmt)
                if fmt == 12:
                    break
        if best is None:
            return set(), "no usable cmap"
        base, fmt = best
        found = set()
        if fmt == 4:
            segx2 = struct.unpack(">H", font_bytes[base + 6:base + 8])[0]
            seg = segx2 // 2
            ends = struct.unpack(">%dH" % seg, font_bytes[base + 14:base + 14 + segx2])
            starts = struct.unpack(">%dH" % seg, font_bytes[base + 16 + segx2:base + 16 + segx2 * 2])
            for ch in want:
                cp = ord(ch)
                if cp > 0xFFFF:
                    continue
                for i in range(seg):
                    if starts[i] <= cp <= ends[i]:
                        found.add(ch)
                        break
        else:
            ngroups = struct.unpack(">I", font_bytes[base + 12:base + 16])[0]
            for gi in range(min(ngroups, 40000)):
                s, e, _g = struct.unpack(">III", font_bytes[base + 16 + gi * 12:base + 28 + gi * 12])
                for ch in want:
                    if s <= ord(ch) <= e:
                        found.add(ch)
        return found, "fmt%d" % fmt
    except Exception as ex:
        return set(), "parse error: " + str(ex)[:60]


os.makedirs(OUT, exist_ok=True)
ent, data = walk(EXE)
blob = open(EXE, "rb").read()
cands = [e for e in ent.values() if CJK_FONT_RE.search(e["path"]) and e["size"] > 2000]
print("=== exe 里像字体的条目（%d 个）===" % len(cands))
for e in sorted(cands, key=lambda x: -x["size"])[:20]:
    print("   %-64s %8.1f KB" % (e["path"], e["size"] / 1024))
print()
print("=== 抽出并测字形覆盖（测试串：%s）===" % TEST)
for e in sorted(cands, key=lambda x: -x["size"])[:12]:
    raw = blob[data + e["offset"]:data + e["offset"] + e["size"]]
    magic = raw[:4]
    kind = {b"\x00\x01\x00\x00": "ttf", b"OTTO": "otf", b"wOF2": "woff2", b"wOFF": "woff", b"true": "ttf", b"ttcf": "ttc"}.get(magic, "?")
    name = os.path.basename(e["path"])
    p = os.path.join(OUT, name)
    with open(p, "wb") as f:
        f.write(raw)
    got, how = cmap_chars(raw, TEST)
    missing = "".join(c for c in TEST if c not in got)
    print("   %-46s %8.1f KB  %-5s  %s  缺: %s" % (name, e["size"] / 1024, kind, how, missing if missing else "无 ✓"))
print()
print("=== 脚本里字体是怎么用的（找 font/fallback 设置）===")
gd = [e for e in ent.values() if e["path"].endswith(".gd") and e["size"] < 400000]
hits = 0
for e in gd:
    raw = blob[data + e["offset"]:data + e["offset"] + e["size"]]
    if not raw[:1].isascii():
        continue
    txt = raw.decode("utf-8", "replace")
    for i, line in enumerate(txt.split("\n")):
        s = line.strip()
        if re.search(r"(font|Font|\.ttf|\.otf|fallback)", s) and ("=" in s or "load" in s or "preload" in s):
            print("   %-22s| %s" % (os.path.basename(e["path"]), s[:120]))
            hits += 1
            if hits > 18:
                break
    if hits > 18:
        break
