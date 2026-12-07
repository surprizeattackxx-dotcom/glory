#!/usr/bin/env python3
"""List and apply GLORY palettes (curated built-ins + Noctalia community palettes if present)."""
from __future__ import annotations

import argparse
import importlib.util
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILTIN_FILE = ROOT / "core" / "palettes.json"


def _apply_mod():
    spec = importlib.util.spec_from_file_location("apply_palette", ROOT / "scripts" / "apply-palette.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _norm_entry(name: str, raw: dict, source: str, ap) -> dict:
    # Fill sensible onSurface if a catalog entry only gives surface + surface_container
    surf = ap._hex(raw.get("surface"), "#15162e")
    r, g, b = ap._rgb(surf)
    luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
    fixed = {
        "primary": raw.get("primary"),
        "onPrimary": raw.get("onPrimary") or raw.get("on_primary"),
        "primaryContainer": raw.get("primaryContainer") or raw.get("primary_container"),
        "secondary": raw.get("secondary"),
        "onSecondary": raw.get("onSecondary") or raw.get("on_secondary"),
        "tertiary": raw.get("tertiary"),
        "error": raw.get("error"),
        "onError": raw.get("onError") or raw.get("on_error"),
        "surface": surf,
        "surfaceContainerLow": raw.get("surfaceContainerLow") or raw.get("surface_container_low"),
        "surfaceContainer": raw.get("surfaceContainer") or raw.get("surface_container"),
        "surfaceContainerHigh": raw.get("surfaceContainerHigh") or raw.get("surface_container_high"),
        "surfaceContainerHighest": raw.get("surfaceContainerHighest") or raw.get("surface_container_highest"),
        "onSurface": raw.get("onSurface") or raw.get("on_surface") or ("#181820" if luma > 0.55 else "#ece9f4"),
        "onSurfaceVariant": raw.get("onSurfaceVariant") or raw.get("on_surface_variant"),
        "outline": raw.get("outline"),
        "outlineVariant": raw.get("outlineVariant") or raw.get("outline_variant"),
        "shadow": raw.get("shadow"),
    }
    p = ap.normalize_palette(fixed)
    p["mode"] = "light" if luma > 0.55 else "dark"
    return {
        "name": name,
        "source": source,
        "swatches": [p["surface"], p["surfaceContainer"], p["primary"], p["secondary"], p["tertiary"], p["error"]],
        "palette": p,
    }


def _lab(hex_: str) -> tuple[float, float, float]:
    """sRGB hex -> OKLab, for judging whether two palettes look the same."""
    def lin(c: float) -> float:
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(int(hex_[i:i + 2], 16)) for i in (1, 3, 5))
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


_KEY_COLORS = ("surface", "primary", "secondary", "tertiary")


def _same_look(a: dict, b: dict, tol: float = 1.5) -> bool:
    """True when every key colour of two palettes is within tol OKLab units (x100): a re-badged copy."""
    return all(
        sum((x - y) ** 2 for x, y in zip(_lab(a[k]), _lab(b[k]))) ** 0.5 * 100 < tol
        for k in _KEY_COLORS
    )


def list_palettes(state_dir: Path | None = None, cfg_dir: Path | None = None) -> list[dict]:
    ap = _apply_mod()
    seen: set[str] = set()
    out: list[dict] = []

    def add(name: str, raw: dict, source: str) -> None:
        key = name.strip().lower()
        if not key or key in seen or not isinstance(raw, dict):
            return
        entry = _norm_entry(name.strip(), raw, source, ap)
        # Same name, or the same colours under another name (catalog re-badges): first one wins.
        if any(_same_look(entry["palette"], o["palette"]) for o in out):
            return
        seen.add(key)
        out.append(entry)

    if BUILTIN_FILE.is_file():
        for entry in json.loads(BUILTIN_FILE.read_text(encoding="utf-8")):
            add(entry.get("name", ""), entry, "glory")

    cfg = cfg_dir or Path(os.environ.get("XDG_CONFIG_HOME") or (Path.home() / ".config"))
    custom_file = cfg / "glory" / "custom-palettes.json"
    if custom_file.is_file():
        try:
            for entry in json.loads(custom_file.read_text(encoding="utf-8")):
                add(entry.get("name", ""), entry, "wallpaper")
        except Exception:
            pass

    sdir = state_dir or (Path(os.environ.get("XDG_STATE_HOME") or (Path.home() / ".local" / "state")) / "noctalia" / "community-palettes")
    if sdir.is_dir():
        for f in sorted(sdir.glob("*.json")):
            try:
                data = json.loads(f.read_text(encoding="utf-8"))
                dark = data.get("dark") or data
                add(data.get("base") or f.stem, dark, "community")
            except Exception:
                pass
        cat = sdir / ".catalog" / "palettes.json"
        if cat.is_file():
            try:
                for entry in json.loads(cat.read_text(encoding="utf-8")):
                    dark = entry.get("dark")
                    if dark:
                        add(entry.get("name", ""), dark, "catalog")
            except Exception:
                pass
    return out


def apply_palette_by_name(name: str, cfg_dir: Path | None = None, state_dir: Path | None = None) -> dict | None:
    ap = _apply_mod()
    target = name.strip().lower()
    for item in list_palettes(state_dir=state_dir, cfg_dir=cfg_dir):
        if item["name"].lower() == target:
            cfg = cfg_dir or Path(os.environ.get("XDG_CONFIG_HOME") or (Path.home() / ".config"))
            out_path = cfg / "glory" / "palette.json"
            ap._atomic_write(out_path, json.dumps(item["palette"], indent=2) + "\n")
            return item
    return None


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="List and apply GLORY palettes.")
    parser.add_argument("--list", action="store_true", help="List available palettes as JSON")
    parser.add_argument("--apply", help="Write palette.json for the named palette")
    args = parser.parse_args(argv)

    if args.list:
        print(json.dumps(list_palettes()))
        return 0
    if args.apply:
        res = apply_palette_by_name(args.apply)
        if not res:
            print(json.dumps({"error": f"unknown palette: {args.apply}"}), file=sys.stderr)
            return 1
        print(json.dumps({"applied": res["name"]}))
        return 0
    parser.print_usage(sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
