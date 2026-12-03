#!/usr/bin/env python3
"""Generate a full 18-token GLORY palette from a wallpaper image (or seed hex).

Saves the generated swatch to ~/.config/glory/custom-palettes.json and writes
~/.config/glory/palette.json so Theme.qml and ThemeSync.qml update live.
"""
from __future__ import annotations

import argparse
import colorsys
import importlib.util
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _apply_mod():
    spec = importlib.util.spec_from_file_location("apply_palette", ROOT / "scripts" / "apply-palette.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _hls_hex(h: float, l: float, s: float) -> str:
    r, g, b = colorsys.hls_to_rgb(h % 1.0, max(0.0, min(1.0, l)), max(0.0, min(1.0, s)))
    return f"#{round(r * 255):02x}{round(g * 255):02x}{round(b * 255):02x}"


def extract_colors_from_image(image_path: Path) -> list[tuple[int, int, int]]:
    from PIL import Image

    Image.MAX_IMAGE_PIXELS = None
    with Image.open(image_path) as im:
        im = im.convert("RGB")
        im.thumbnail((160, 160))
        q = im.quantize(colors=8, method=Image.Quantize.MEDIANCUT)
        pal = q.getpalette()
        counts = sorted(q.getcolors(), reverse=True)
        total = max(1, sum(c for c, _ in counts))
        scored = []
        for c, idx in counts:
            r, g, b = pal[idx * 3: idx * 3 + 3]
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            vivid = s * min(1.0, l * 4.0) * min(1.0, (1.0 - l) * 4.0)
            score = (c / total) ** 0.55 * (0.08 + vivid)
            scored.append((score, (r, g, b)))
        scored.sort(key=lambda x: x[0], reverse=True)
        return [rgb for _, rgb in scored]


def palette_from_rgb_list(rgbs: list[tuple[int, int, int]]) -> dict[str, str]:
    r0, g0, b0 = rgbs[0]
    h0, _, s0 = colorsys.rgb_to_hls(r0 / 255, g0 / 255, b0 / 255)
    # Pick a secondary accent from remaining colors if distinct enough, else hue-shift
    h1, s1 = (h0 + 0.14) % 1.0, max(0.45, s0)
    for r, g, b in rgbs[1:]:
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        dh = min(abs(h - h0), 1.0 - abs(h - h0))
        if dh > 0.08 and s > 0.22 and 0.15 < l < 0.85:
            h1, s1 = h, max(0.42, s)
            break

    h2 = (h0 - 0.18) % 1.0
    primary = _hls_hex(h0, 0.76, max(0.55, min(0.92, s0)))
    secondary = _hls_hex(h1, 0.74, max(0.45, min(0.85, s1)))
    tertiary = _hls_hex(h2, 0.72, max(0.45, min(0.80, s0 * 0.9)))
    surface = _hls_hex(h0, 0.08, min(0.32, s0 * 0.45))
    surface_container = _hls_hex(h0, 0.13, min(0.34, s0 * 0.45))
    on_surface = _hls_hex(h0, 0.92, 0.14)
    on_primary = _hls_hex(h0, 0.12, 0.25)

    return {
        "primary": primary,
        "onPrimary": on_primary,
        "secondary": secondary,
        "tertiary": tertiary,
        "error": "#ed8296",
        "surface": surface,
        "surfaceContainer": surface_container,
        "onSurface": on_surface,
    }


def generate_and_save(image_path: str | None = None, seed_hex: str | None = None, name: str | None = None, cfg_dir: Path | None = None) -> dict:
    ap = _apply_mod()
    if image_path:
        p = Path(os.path.expanduser(image_path))
        rgbs = extract_colors_from_image(p)
        swatch_name = name or f"Wall: {p.stem[:24]}"
    elif seed_hex:
        rgbs = [ap._rgb(seed_hex)]
        swatch_name = name or f"Wall {ap._hex(seed_hex)}"
    else:
        raise ValueError("Provide image_path or seed_hex")

    raw = palette_from_rgb_list(rgbs)
    norm = ap.normalize_palette(raw)
    norm["mode"] = "dark"

    cfg = cfg_dir or Path(os.environ.get("XDG_CONFIG_HOME") or (Path.home() / ".config"))
    glory_cfg = cfg / "glory"
    ap._atomic_write(glory_cfg / "palette.json", json.dumps(norm, indent=2) + "\n")

    custom_file = glory_cfg / "custom-palettes.json"
    entries = []
    if custom_file.is_file():
        try:
            entries = json.loads(custom_file.read_text(encoding="utf-8"))
        except Exception:
            entries = []
    entries = [e for e in entries if str(e.get("name", "")).lower() != swatch_name.lower()]
    entries.insert(0, {"name": swatch_name, **norm})
    entries = entries[:12]
    ap._atomic_write(custom_file, json.dumps(entries, indent=2) + "\n")
    return {"name": swatch_name, "palette": norm}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Extract a full GLORY palette from a wallpaper.")
    parser.add_argument("image", nargs="?", help="Path to wallpaper image")
    parser.add_argument("--hex", help="Fallback seed hex colour if no image is given")
    parser.add_argument("--name", help="Custom swatch name")
    args = parser.parse_args(argv)

    res = generate_and_save(image_path=args.image, seed_hex=args.hex, name=args.name)
    print(json.dumps({"name": res["name"], "primary": res["palette"]["primary"], "surface": res["palette"]["surface"]}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
