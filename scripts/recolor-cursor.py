#!/usr/bin/env python3
"""Generate a palette-matched Xcursor theme (glory-cursor-a / -b) using pure stdlib Python.

Alternates between glory-cursor-a and glory-cursor-b so `hyprctl setcursor` hot-reloads
the new cursor color immediately without flashing Adwaita.
"""
from __future__ import annotations

import argparse
import os
import struct
import subprocess
import sys
from pathlib import Path


def _rgb(h: str) -> tuple[int, int, int]:
    h = (h or "#3ad6ff").strip().lstrip("#")
    if len(h) == 8:
        h = h[2:]
    if len(h) != 6:
        return (58, 214, 255)
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def _write_xcursor(path: Path, size: int, xhot: int, yhot: int, pixels: bytes) -> None:
    """Write a single-image Xcursor file (premultiplied BGRA/ARGB little-endian uint32)."""
    # File header: magic 'Xcur' (4), header=16 (4), version=0x10000 (4), ntoc=1 (4)
    # TOC entry: type=0xfffd0002 (IMAGE), subtype=size, position=28
    # Image chunk: header=36, type=0xfffd0002, subtype=size, version=1,
    #              width, height, xhot, yhot, delay=0, followed by width*height uint32s
    file_hdr = struct.pack("<4sIII", b"Xcur", 16, 0x00010000, 1)
    toc = struct.pack("<III", 0xFFFD0002, size, 28)
    img_hdr = struct.pack("<IIIIIIIII", 36, 0xFFFD0002, size, 1, size, size, xhot, yhot, 0)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(file_hdr + toc + img_hdr + pixels)


def _point_in_poly(x: float, y: float, poly: list[tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi):
            inside = not inside
        j = i
    return inside


def _dist_seg(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    d2 = vx * vx + vy * vy
    t = 0.0 if d2 <= 1e-9 else max(0.0, min(1.0, (wx * vx + wy * vy) / d2))
    dx, dy = px - (ax + t * vx), py - (ay + t * vy)
    return (dx * dx + dy * dy) ** 0.5


def _render_polygon_cursor(
    size: int,
    poly: list[tuple[float, float]],
    fill: tuple[int, int, int],
    outline: tuple[int, int, int],
    accent: tuple[int, int, int],
) -> bytes:
    buf = bytearray(size * size * 4)
    n = len(poly)
    for y in range(size):
        py = y + 0.5
        for x in range(size):
            px = x + 0.5
            inside = _point_in_poly(px, py, poly)
            d_edge = min(_dist_seg(px, py, poly[i][0], poly[i][1], poly[(i + 1) % n][0], poly[(i + 1) % n][1]) for i in range(n))
            if inside:
                if d_edge < 1.35:
                    r, g, b, a = outline[0], outline[1], outline[2], 255
                else:
                    # Subtle diagonal blend from fill -> accent
                    t = max(0.0, min(1.0, (x + y) / (size * 1.35)))
                    r = round(fill[0] + (accent[0] - fill[0]) * t * 0.35)
                    g = round(fill[1] + (accent[1] - fill[1]) * t * 0.35)
                    b = round(fill[2] + (accent[2] - fill[2]) * t * 0.35)
                    a = 255
            elif d_edge < 1.55:
                cov = max(0.0, min(1.0, 1.55 - d_edge))
                r, g, b, a = outline[0], outline[1], outline[2], round(cov * 255)
            else:
                r = g = b = a = 0
            # Premultiplied ARGB32 (little-endian: B, G, R, A)
            pr = (r * a + 127) // 255
            pg = (g * a + 127) // 255
            pb = (b * a + 127) // 255
            off = (y * size + x) * 4
            buf[off : off + 4] = struct.pack("<BBBB", pb, pg, pr, a)
    return bytes(buf)


def _render_ibeam(size: int, fill: tuple[int, int, int], outline: tuple[int, int, int]) -> bytes:
    buf = bytearray(size * size * 4)
    cx = size // 2
    for y in range(size):
        for x in range(size):
            in_stem = abs(x - cx) <= 1 and 4 <= y <= size - 5
            in_cap = (y in (4, 5, size - 6, size - 5)) and abs(x - cx) <= 4
            on_out = (abs(x - cx) <= 2 and 3 <= y <= size - 4) or (y in (3, 6, size - 7, size - 4) and abs(x - cx) <= 5)
            if in_stem or in_cap:
                r, g, b, a = fill[0], fill[1], fill[2], 255
            elif on_out:
                r, g, b, a = outline[0], outline[1], outline[2], 230
            else:
                r = g = b = a = 0
            pr = (r * a + 127) // 255
            pg = (g * a + 127) // 255
            pb = (b * a + 127) // 255
            off = (y * size + x) * 4
            buf[off : off + 4] = struct.pack("<BBBB", pb, pg, pr, a)
    return bytes(buf)


def generate_cursor_theme(
    primary: str,
    surface: str = "#0b0c14",
    secondary: str = "#7c4dff",
    icons_dir: Path | None = None,
    size: int = 24,
    apply_hypr: bool = True,
) -> str:
    base = icons_dir or (Path(os.environ.get("XDG_DATA_HOME") or (Path.home() / ".local" / "share")) / "icons")
    state_file = base / ".glory-cursor-slot"
    prev = state_file.read_text(encoding="utf-8").strip() if state_file.is_file() else "b"
    slot = "b" if prev == "a" else "a"
    theme_name = f"glory-cursor-{slot}"
    tdir = base / theme_name
    cdir = tdir / "cursors"
    cdir.mkdir(parents=True, exist_ok=True)

    fill = _rgb(primary)
    outline = _rgb(surface)
    accent = _rgb(secondary)

    # Modern sleek pointer polygon (scaled to `size`)
    s = size / 24.0
    arrow_poly = [
        (3.0 * s, 2.0 * s),
        (3.0 * s, 20.0 * s),
        (7.8 * s, 15.6 * s),
        (11.0 * s, 21.8 * s),
        (13.6 * s, 20.4 * s),
        (10.5 * s, 14.3 * s),
        (16.6 * s, 14.0 * s),
    ]
    hand_poly = [
        (8.0 * s, 2.5 * s),
        (11.0 * s, 2.5 * s),
        (11.5 * s, 9.5 * s),
        (17.5 * s, 10.5 * s),
        (17.0 * s, 19.5 * s),
        (13.5 * s, 22.0 * s),
        (7.5 * s, 22.0 * s),
        (4.5 * s, 15.5 * s),
        (6.5 * s, 13.5 * s),
        (8.0 * s, 15.0 * s),
    ]

    _write_xcursor(cdir / "left_ptr", size, round(3 * s), round(2 * s), _render_polygon_cursor(size, arrow_poly, fill, outline, accent))
    _write_xcursor(cdir / "hand2", size, round(9 * s), round(3 * s), _render_polygon_cursor(size, hand_poly, fill, outline, accent))
    _write_xcursor(cdir / "xterm", size, size // 2, size // 2, _render_ibeam(size, fill, outline))

    aliases = {
        "left_ptr": ["default", "arrow", "top_left_arrow", "right_ptr"],
        "hand2": ["pointer", "hand1", "grab", "grabbing"],
        "xterm": ["text", "ibeam"],
    }
    for src, links in aliases.items():
        for ln in links:
            dst = cdir / ln
            if dst.exists() or dst.is_symlink():
                dst.unlink()
            dst.symlink_to(src)

    (tdir / "index.theme").write_text(
        f"[Icon Theme]\nName={theme_name}\nComment=GLORY dynamic palette cursor\nInherits=Adwaita,breeze_cursors\n",
        encoding="utf-8",
    )
    state_file.write_text(slot + "\n", encoding="utf-8")

    if apply_hypr:
        try:
            subprocess.run(["hyprctl", "setcursor", theme_name, str(size)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
        except (OSError, subprocess.SubprocessError):
            pass
    return theme_name


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Generate and apply a palette-matched Xcursor theme.")
    parser.add_argument("--primary", required=True)
    parser.add_argument("--surface", default="#0b0c14")
    parser.add_argument("--secondary", default="#7c4dff")
    parser.add_argument("--size", type=int, default=24)
    parser.add_argument("--no-apply", action="store_true")
    args = parser.parse_args(sys.argv[1:] if argv is None else argv)
    name = generate_cursor_theme(args.primary, args.surface, args.secondary, size=args.size, apply_hypr=not args.no_apply)
    print(name)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
