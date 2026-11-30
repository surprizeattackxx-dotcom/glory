#!/usr/bin/env python3
"""Picker index for every wallpaper: dominant colour (colour filter), a small WebP thumbnail
(so the picker never decodes 4K files while you scroll), resolution, and the cached character
cut-out map if there is one (pop-out cards).
Writes ~/.cache/glory/wallcolors.json: { "/path.png": {"mtime", "hex", "bucket", "thumb", "res", "field"} }.
Only new or changed files are re-read; cut-out paths are refreshed every run (cheap).

    wallcolors.py [DIR]
"""
import colorsys
import hashlib
import importlib.util
import json
import os
import sys

from PIL import Image

Image.MAX_IMAGE_PIXELS = None
DIR = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Pictures/wallpapers")
OUT = os.path.expanduser("~/.cache/glory/wallcolors.json")
THUMBS = os.path.expanduser("~/.cache/glory/thumbs")
TW, TH = 480, 270

_spec = importlib.util.spec_from_file_location("poke_outline", os.path.join(os.path.dirname(os.path.abspath(__file__)), "poke-outline.py"))
_po = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_po)


def field_for(path):
    try:
        hit = _po.cached(path)
    except OSError:
        return ""
    return hit[1].split()[0] if hit and hit[0] == 0 else ""
EXT = (".png", ".jpg", ".jpeg", ".webp")


def bucket(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    if l < 0.08 or (l < 0.16 and s < 0.4):
        return "dark"
    if l > 0.82 and s < 0.35:
        return "light"
    if s < 0.18:
        return "dark" if l < 0.5 else "light"
    deg = h * 360
    for limit, name in ((15, "red"), (42, "orange"), (68, "yellow"), (160, "green"), (195, "cyan"),
                        (255, "blue"), (290, "purple"), (338, "pink"), (361, "red")):
        if deg < limit:
            return name
    return "red"


def analyse(path):
    """(dominant rgb, thumbnail path, "WxH")"""
    with Image.open(path) as im:
        res = "%dx%d" % im.size
        im.draft("RGB", (TW * 2, TH * 2))
        im = im.convert("RGB")
        # 16:9 cover crop, the same framing the wallpaper uses
        w, h = im.size
        sc = max(TW / w, TH / h)
        big = im.resize((max(TW, round(w * sc)), max(TH, round(h * sc))), Image.LANCZOS)
        l, t = (big.width - TW) // 2, (big.height - TH) // 2
        thumb = big.crop((l, t, l + TW, t + TH))
        os.makedirs(THUMBS, exist_ok=True)
        tp = os.path.join(THUMBS, hashlib.sha1(path.encode()).hexdigest()[:16] + ".webp")
        thumb.save(tp, "WEBP", quality=80)
        im = thumb.copy()
        im.thumbnail((96, 96))
        q = im.quantize(colors=8, method=Image.Quantize.MEDIANCUT)
        pal = q.getpalette()
        counts = sorted(q.getcolors(), reverse=True)
        best, best_score = None, -1.0
        total = sum(c for c, _ in counts)
        for c, idx in counts:
            r, g, b = pal[idx * 3: idx * 3 + 3]
            _, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            # area matters most, but a vivid colour beats a big grey
            vivid = s * min(1.0, l * 4.0) * min(1.0, (1.0 - l) * 4.0)   # saturation that's actually visible
            score = (c / total) ** 0.6 * (0.08 + vivid)
            if score > best_score:
                best, best_score = (r, g, b), score
        return best, tp, res


def main():
    try:
        with open(OUT) as f:
            data = json.load(f)
    except Exception:
        data = {}
    seen = set()
    changed = False
    if not os.path.isdir(DIR):
        print(len(data))
        return
    for name in sorted(os.listdir(DIR)):
        if not name.lower().endswith(EXT):
            continue
        p = os.path.join(DIR, name)
        seen.add(p)
        mt = os.path.getmtime(p)
        fp = field_for(p)
        if p in data and data[p].get("mtime") == mt and data[p].get("v") == 3 and os.path.exists(data[p].get("thumb", "")):
            if data[p].get("field", "") != fp:
                data[p]["field"] = fp; changed = True
            continue
        try:
            (r, g, b), tp, res = analyse(p)
        except Exception:
            continue
        data[p] = {"v": 3, "mtime": mt, "hex": "#%02x%02x%02x" % (r, g, b), "bucket": bucket(r, g, b), "thumb": tp, "res": res, "field": fp}
        changed = True
    for p in list(data):
        if p not in seen:
            del data[p]; changed = True
    if changed or not os.path.exists(OUT):
        os.makedirs(os.path.dirname(OUT), exist_ok=True)
        tmp = OUT + ".tmp"
        with open(tmp, "w") as f:
            json.dump(data, f)
        os.replace(tmp, OUT)
    print(len(data))


if __name__ == "__main__":
    main()
