#!/usr/bin/env python3
"""Dominant colour of every wallpaper, for the picker's colour filter.
Writes ~/.cache/glory/wallcolors.json: { "/path.png": {"mtime": .., "hex": "#rrggbb", "bucket": "blue"} }.
Only new or changed files are analysed.

    wallcolors.py [DIR]
"""
import colorsys
import json
import os
import sys

from PIL import Image

Image.MAX_IMAGE_PIXELS = None
DIR = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Pictures/wallpapers")
OUT = os.path.expanduser("~/.cache/glory/wallcolors.json")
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


def dominant(path):
    with Image.open(path) as im:
        im.draft("RGB", (256, 256))
        im = im.convert("RGB")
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
        return best


def main():
    try:
        data = json.load(open(OUT))
    except Exception:
        data = {}
    seen = set()
    changed = False
    for name in sorted(os.listdir(DIR)):
        if not name.lower().endswith(EXT):
            continue
        p = os.path.join(DIR, name)
        seen.add(p)
        mt = os.path.getmtime(p)
        if p in data and data[p].get("mtime") == mt and data[p].get("v") == 2:
            continue
        try:
            r, g, b = dominant(p)
        except Exception:
            continue
        data[p] = {"v": 2, "mtime": mt, "hex": "#%02x%02x%02x" % (r, g, b), "bucket": bucket(r, g, b)}
        changed = True
    for p in list(data):
        if p not in seen:
            del data[p]; changed = True
    if changed or not os.path.exists(OUT):
        os.makedirs(os.path.dirname(OUT), exist_ok=True)
        tmp = OUT + ".tmp"
        json.dump(data, open(tmp, "w"))
        os.replace(tmp, OUT)
    print(len(data))


if __name__ == "__main__":
    main()
