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


def list_palettes(state_dir: Path | None = None, cfg_dir: Path | None = None) -> list[dict]:
    ap = _apply_mod()
    seen: set[str] = set()
    out: list[dict] = []

    def add(name: str, raw: dict, source: str) -> None:
        key = name.strip().lower()
        if not key or key in seen or not isinstance(raw, dict):
            return
        seen.add(key)
        out.append(_norm_entry(name.strip(), raw, source, ap))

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
