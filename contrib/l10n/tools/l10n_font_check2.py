"""Locate the font magic inside Godot .fontdata and test JP/CN glyph coverage properly.

Usage:
    python l10n_font_check2.py [--fonts DIR]

Defaults to ../data/fonts relative to this script (the output directory of l10n_font_check.py).
"""
import argparse
import glob
import os
import struct

_HERE = os.path.dirname(os.path.abspath(__file__))
_ap = argparse.ArgumentParser(description="Check JP/CN glyph coverage of extracted .fontdata files.")
_ap.add_argument("--fonts", default=os.path.join(_HERE, os.pardir, "data", "fonts"),
                 help="directory holding *.fontdata (default: ../data/fonts)")
_ARGS = _ap.parse_args()

FONTS = glob.glob(os.path.join(os.path.abspath(_ARGS.fonts), "*.fontdata"))
JP = "あいうえおアイウエオかきくけこサシスセソ日本語漢字拘束警戒度脱出装備耐久"
CN = "中文拘束警戒度装备脱下解锁获得失去提示确认取消返回关闭"
MAGICS = [b"OTTO", b"\x00\x01\x00\x00", b"true", b"ttcf", b"wOF2"]


def find_magic(b):
    for m in MAGICS:
        i = b.find(m)
        if 0 <= i < 4096:
            return i, m
        j = b.find(m)
        if j >= 0:
            return j, m
    return -1, b""


def coverage(font, want):
    try:
        n = struct.unpack(">H", font[4:6])[0]
        tabs = {}
        for i in range(n):
            off = 12 + i * 16
            tag = font[off:off + 4].decode("latin-1", "replace")
            toff, tlen = struct.unpack(">II", font[off + 8:off + 16])
            tabs[tag] = (toff, tlen)
        if "cmap" not in tabs:
            return None, "no cmap (n=%d, tags=%s)" % (n, ",".join(sorted(tabs)[:8]))
        co = tabs["cmap"][0]
        cnt = struct.unpack(">H", font[co + 2:co + 4])[0]
        best = None
        for i in range(cnt):
            pid, eid, sub = struct.unpack(">HHI", font[co + 4 + i * 8:co + 12 + i * 8])
            fmt = struct.unpack(">H", font[co + sub:co + sub + 2])[0]
            if fmt in (4, 12) and (pid, eid) in ((3, 1), (3, 10), (0, 3), (0, 4), (0, 6)):
                best = (co + sub, fmt)
                if fmt == 12:
                    break
        if best is None:
            return None, "no usable cmap"
        base, fmt = best
        got = set()
        if fmt == 4:
            segx2 = struct.unpack(">H", font[base + 6:base + 8])[0]
            seg = segx2 // 2
            ends = struct.unpack(">%dH" % seg, font[base + 14:base + 14 + segx2])
            starts = struct.unpack(">%dH" % seg, font[base + 16 + segx2:base + 16 + segx2 * 2])
            for ch in want:
                cp = ord(ch)
                if cp > 0xFFFF:
                    continue
                for i in range(seg):
                    if starts[i] <= cp <= ends[i]:
                        got.add(ch)
                        break
        else:
            ng = struct.unpack(">I", font[base + 12:base + 16])[0]
            for gi in range(min(ng, 80000)):
                s, e, _ = struct.unpack(">III", font[base + 16 + gi * 12:base + 28 + gi * 12])
                for ch in want:
                    if s <= ord(ch) <= e:
                        got.add(ch)
        return got, "fmt%d 组数%s" % (fmt, "?" if fmt == 4 else ng)
    except Exception as ex:
        return None, "解析异常: " + str(ex)[:70]


print("找到的 fontdata: %d 个" % len(FONTS))
for p in FONTS:
    raw = open(p, "rb").read()
    off, magic = find_magic(raw)
    name = os.path.basename(p)
    print("=== %s (%.2f MB)" % (name, len(raw) / 1048576))
    if off < 0:
        print("    ✗ 找不到字体 magic，前 16 字节: " + raw[:16].hex())
        continue
    kind = {b"OTTO": "OTF/CFF", b"\x00\x01\x00\x00": "TTF", b"true": "TTF(true)", b"ttcf": "TTC", b"wOF2": "WOFF2"}.get(magic, "?")
    print("    字体起始偏移 %d，类型 %s" % (off, kind))
    font = raw[off:]
    for label, want in (("日文", JP), ("中文", CN)):
        got, how = coverage(font, want)
        if got is None:
            print("    %s: ✗ %s" % (label, how))
        else:
            miss = "".join(c for c in want if c not in got)
            print("    %s: 覆盖 %d/%d (%s)  缺: %s" % (label, len(got), len(want), how, miss if miss else "无 ✓"))
    # 看名字表里字体自称什么
    try:
        n = struct.unpack(">H", font[4:6])[0]
        for i in range(n):
            o = 12 + i * 16
            tag = font[o:o + 4]
            if tag == b"name":
                toff, tlen = struct.unpack(">II", font[o + 8:o + 16])
                cnt = struct.unpack(">H", font[toff + 2:toff + 4])[0]
                so = struct.unpack(">H", font[toff + 4:toff + 6])[0]
                for k in range(min(cnt, 12)):
                    pid, eid, lid, nid, ln, off2 = struct.unpack(">HHHHHH", font[toff + 6 + k * 12:toff + 18 + k * 12])
                    if nid in (1, 2, 4) and ln < 80:
                        seg = font[toff + so + off2:toff + so + off2 + ln]
                        try:
                            s = seg.decode("utf-16-be") if pid == 3 else seg.decode("latin-1")
                        except Exception:
                            s = repr(seg)
                        if s.strip():
                            print("    name[%d] %s" % (nid, s.strip()[:70]))
                break
    except Exception:
        pass
