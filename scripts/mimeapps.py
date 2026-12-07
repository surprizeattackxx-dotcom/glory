#!/usr/bin/env python3
"""Read and edit XDG mimeapps.list default application associations."""
from __future__ import annotations

import json
import os
import sys
import tempfile
from pathlib import Path

QUICK_GROUPS: list[dict] = [
    {
        "id": "browser",
        "label": "Web Browser",
        "mimes": [
            "x-scheme-handler/http",
            "x-scheme-handler/https",
            "text/html",
            "application/xhtml+xml",
        ],
    },
    {
        "id": "files",
        "label": "File Manager",
        "mimes": ["inode/directory"],
    },
    {
        "id": "editor",
        "label": "Text Editor",
        "mimes": ["text/plain"],
    },
    {
        "id": "pdf",
        "label": "PDF Viewer",
        "mimes": ["application/pdf"],
    },
    {
        "id": "image",
        "label": "Image Viewer",
        "mimes": ["image/png", "image/jpeg", "image/webp", "image/gif"],
    },
    {
        "id": "video",
        "label": "Video Player",
        "mimes": ["video/mp4", "video/x-matroska", "video/webm"],
    },
    {
        "id": "audio",
        "label": "Audio Player",
        "mimes": ["audio/mpeg", "audio/flac", "audio/ogg"],
    },
    {
        "id": "archive",
        "label": "Archive Manager",
        "mimes": [
            "application/zip",
            "application/x-tar",
            "application/gzip",
            "application/x-7z-compressed",
            "application/vnd.rar",
        ],
    },
]

SECTION_DEFAULTS = "Default Applications"


def default_mimeapps_path() -> Path:
    cfg = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(cfg) / "mimeapps.list"


def app_dirs() -> list[Path]:
    dirs: list[Path] = []
    xdg_data = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local/share")
    dirs.append(Path(xdg_data) / "applications")
    dirs.append(Path.home() / ".local/share/flatpak/exports/share/applications")
    for base in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":"):
        if base:
            dirs.append(Path(base) / "applications")
    dirs.append(Path("/var/lib/flatpak/exports/share/applications"))
    seen: set[Path] = set()
    out: list[Path] = []
    for d in dirs:
        if d not in seen and d.is_dir():
            seen.add(d)
            out.append(d)
    return out


def scan_desktop_apps(dirs: list[Path] | None = None) -> tuple[dict[str, dict], dict[str, list[str]]]:
    """Return (apps_by_id, mime_to_ids)."""
    apps: dict[str, dict] = {}
    mime_map: dict[str, list[str]] = {}
    for d in (app_dirs() if dirs is None else dirs):
        try:
            entries = sorted(d.glob("*.desktop"))
        except OSError:
            continue
        for p in entries:
            did = p.name
            if did in apps:
                continue
            name = ""
            mimes: list[str] = []
            no_display = False
            in_entry = False
            try:
                for raw in p.read_text(encoding="utf-8", errors="ignore").splitlines():
                    line = raw.strip()
                    if not line or line.startswith("#"):
                        continue
                    if line.startswith("["):
                        in_entry = line == "[Desktop Entry]"
                        continue
                    if not in_entry or "=" not in line:
                        continue
                    k, v = line.split("=", 1)
                    k = k.strip()
                    v = v.strip()
                    if k == "Name" and not name:
                        name = v
                    elif k == "MimeType":
                        mimes = [m.strip() for m in v.split(";") if m.strip()]
                    elif k == "NoDisplay" and v.lower() == "true":
                        no_display = True
            except OSError:
                continue
            if not name:
                name = did[:-8] if did.endswith(".desktop") else did
            if no_display and not mimes:
                continue
            apps[did] = {"id": did, "name": name, "noDisplay": no_display}
            for m in mimes:
                mime_map.setdefault(m, []).append(did)
    return apps, mime_map


def parse_mimeapps(path: Path) -> list[tuple[str, list[str]]]:
    """Parse mimeapps.list into [(section_name, raw_lines)] preserving order & comments."""
    if not path.is_file():
        return []
    sections: list[tuple[str, list[str]]] = []
    cur_name = ""
    cur_lines: list[str] = []
    for raw in path.read_text(encoding="utf-8", errors="ignore").splitlines():
        s = raw.strip()
        if s.startswith("[") and s.endswith("]"):
            if cur_name or cur_lines:
                sections.append((cur_name, cur_lines))
            cur_name = s[1:-1].strip()
            cur_lines = []
        else:
            cur_lines.append(raw)
    if cur_name or cur_lines:
        sections.append((cur_name, cur_lines))
    return sections


def get_defaults(sections: list[tuple[str, list[str]]]) -> dict[str, str]:
    out: dict[str, str] = {}
    for name, lines in sections:
        if name != SECTION_DEFAULTS:
            continue
        for raw in lines:
            s = raw.strip()
            if not s or s.startswith("#") or "=" not in s:
                continue
            k, v = s.split("=", 1)
            k = k.strip()
            first = next((x.strip() for x in v.split(";") if x.strip()), "")
            if k and first:
                out[k] = first
    return out


def write_sections(path: Path, sections: list[tuple[str, list[str]]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    out_lines: list[str] = []
    for idx, (name, lines) in enumerate(sections):
        if idx > 0 and out_lines and out_lines[-1] != "":
            out_lines.append("")
        if name:
            out_lines.append(f"[{name}]")
        # strip trailing blank lines inside section so formatting stays tidy
        trimmed = list(lines)
        while trimmed and trimmed[-1] == "":
            trimmed.pop()
        out_lines.extend(trimmed)
    text = "\n".join(out_lines) + ("\n" if out_lines else "")
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=".mimeapps.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.replace(tmp, path)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def set_mimes(path: Path, updates: dict[str, str | None]) -> None:
    """Update or remove keys in [Default Applications] while preserving all other sections."""
    sections = parse_mimeapps(path)
    sec_idx = next((i for i, (n, _) in enumerate(sections) if n == SECTION_DEFAULTS), -1)
    if sec_idx < 0:
        sections.append((SECTION_DEFAULTS, []))
        sec_idx = len(sections) - 1

    name, lines = sections[sec_idx]
    new_lines: list[str] = []
    handled: set[str] = set()
    for raw in lines:
        s = raw.strip()
        if not s or s.startswith("#") or "=" not in s:
            new_lines.append(raw)
            continue
        k, v = s.split("=", 1)
        k_s = k.strip()
        if k_s in updates:
            handled.add(k_s)
            val = updates[k_s]
            if val:
                # keep any fallback handlers after the primary if present
                rest = [x.strip() for x in v.split(";") if x.strip() and x.strip() != val]
                joined = ";".join([val, *rest]) + ";"
                new_lines.append(f"{k_s}={joined}")
            # if val is None, drop the line
        else:
            new_lines.append(raw)

    for k_s, val in updates.items():
        if k_s not in handled and val:
            new_lines.append(f"{k_s}={val};")

    # keep non-comment key=value lines sorted? Preserve existing order; new keys append cleanly.
    sections[sec_idx] = (name, new_lines)
    write_sections(path, sections)


def build_state(path: Path, dirs: list[Path] | None = None) -> dict:
    apps, mime_map = scan_desktop_apps(dirs)
    sections = parse_mimeapps(path)
    defaults = get_defaults(sections)

    def app_label(did: str) -> str:
        if not did:
            return "unset"
        info = apps.get(did)
        if info:
            return info["name"]
        return did[:-8] if did.endswith(".desktop") else did

    def candidates_for(mimes: list[str], current: str) -> list[dict]:
        seen: set[str] = set()
        out: list[dict] = []
        if current:
            seen.add(current)
            out.append({"id": current, "name": app_label(current)})
        for m in mimes:
            for did in mime_map.get(m, []):
                if did not in seen:
                    seen.add(did)
                    out.append({"id": did, "name": app_label(did)})
        out.sort(key=lambda x: (0 if x["id"] == current else 1, x["name"].lower()))
        return out

    quick_out = []
    for g in QUICK_GROUPS:
        cur = next((defaults[m] for m in g["mimes"] if m in defaults), "")
        quick_out.append({
            "id": g["id"],
            "label": g["label"],
            "mimes": g["mimes"],
            "desktop": cur,
            "appName": app_label(cur),
            "candidates": candidates_for(g["mimes"], cur),
        })

    defaults_out = []
    for mime in sorted(defaults.keys()):
        cur = defaults[mime]
        defaults_out.append({
            "mime": mime,
            "desktop": cur,
            "appName": app_label(cur),
            "candidates": candidates_for([mime], cur),
        })

    all_apps = sorted(
        [{"id": a["id"], "name": a["name"]} for a in apps.values()],
        key=lambda x: (x["name"].lower(), x["id"].lower()),
    )

    return {
        "path": str(path),
        "quick": quick_out,
        "defaults": defaults_out,
        "apps": all_apps,
    }


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    path = default_mimeapps_path()
    if len(args) >= 2 and args[0] == "--file":
        path = Path(args[1])
        args = args[2:]

    cmd = args[0] if args else "list"
    if cmd == "list":
        print(json.dumps(build_state(path)))
        return 0
    if cmd == "set" and len(args) >= 3:
        mimes = [m.strip() for m in args[1].split(",") if m.strip()]
        desktop = args[2].strip()
        if not desktop.endswith(".desktop"):
            desktop += ".desktop"
        set_mimes(path, {m: desktop for m in mimes})
        print(json.dumps(build_state(path)))
        return 0
    if cmd == "set-group" and len(args) >= 3:
        gid = args[1].strip()
        desktop = args[2].strip()
        if not desktop.endswith(".desktop"):
            desktop += ".desktop"
        grp = next((g for g in QUICK_GROUPS if g["id"] == gid), None)
        if not grp:
            print(json.dumps({"error": f"unknown group: {gid}"}), file=sys.stderr)
            return 2
        set_mimes(path, {m: desktop for m in grp["mimes"]})
        print(json.dumps(build_state(path)))
        return 0
    if cmd == "remove" and len(args) >= 2:
        mimes = [m.strip() for m in args[1].split(",") if m.strip()]
        set_mimes(path, {m: None for m in mimes})
        print(json.dumps(build_state(path)))
        return 0

    print(
        json.dumps({"error": "usage: mimeapps.py [--file PATH] <list|set MIME DESKTOP|set-group GROUP DESKTOP|remove MIME>"}),
        file=sys.stderr,
    )
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
