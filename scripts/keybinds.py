#!/usr/bin/env python3
"""List Hyprland binds from the Lua config as JSON for the Spotlight `#` cheat sheet.
(`hyprctl binds -j` is broken with the Lua config on 0.56: invalid JSON, no names.)

    keybinds.py [~/.config/hypr/hyprland.lua]
"""
import json
import os
import re
import sys

def _ipc_prefix(vars_: dict[str, str], key: str = "ipc") -> str:
    val = (vars_.get(key) or vars_.get("ipc") or "").lower()
    return "glory: " if "glory" in val else "noctalia: "


def parse_lua(src: str) -> list[dict[str, str]]:
    # string variables: local terminal = "kitty"
    vars_ = {m.group(1): m.group(2) for m in re.finditer(r'^\s*local\s+(\w+)\s*=\s*"([^"]*)"', src, re.M)}
    vars_.setdefault("mainMod", "SUPER")

    def resolve_keys(expr: str):
        out = ""
        for part in re.split(r"\s*\.\.\s*", expr.strip()):
            if part.startswith('"') and part.endswith('"'):
                out += part[1:-1]
            elif part in vars_:
                out += vars_[part]
            else:
                return None                      # loop variable etc.
        out = re.sub(r"\s*\+\s*", " + ", out.strip())
        return out.replace("mouse:272", "LMB").replace("mouse:273", "RMB").replace("mouse_down", "wheel down").replace("mouse_up", "wheel up")

    def describe(action: str) -> str:
        a = action.strip()
        m = re.match(r'hl\.dsp\.exec_cmd\((.*)\)$', a, re.S)
        if m:
            arg = m.group(1).strip()
            if arg == "menu":
                return _ipc_prefix(vars_, "menu") + "panel-toggle launcher"
            if arg in vars_:
                return "run " + vars_[arg]
            if ".." in arg:          # ipc .. "panel-toggle session"
                parts = [p.strip() for p in re.split(r"\s*\.\.\s*", arg)]
                if parts[0] == "ipc":
                    return _ipc_prefix(vars_, "ipc") + " ".join(p.strip('"') for p in parts[1:])
                return "run " + "".join(vars_.get(p, p.strip('"')) for p in parts)
            s = re.match(r'^"(.*)"$', arg, re.S)
            return "run " + (s.group(1) if s else arg)
        m = re.match(r'hl\.dsp\.global\("([^"]+)"\)', a)
        if m:
            return "shell: " + m.group(1)
        a = re.sub(r"^hl\.dsp\.", "", a)
        a = re.sub(r"\s+", " ", a)
        return a.replace("({ ", " ").replace(" })", "").replace("()", "").replace("(", " ").replace(")", "").replace("{", "").replace("}", "")

    binds = []
    submap = None
    for line in src.splitlines():
        if submap and re.match(r"^end\s*\)", line):
            submap = None
            continue
        sm = re.search(r'hl\.submap\("([^"]+)"\s*,', line) or re.search(r'define_submap\("([^"]+)"', line)
        if sm and "hl.bind" not in line:
            submap = sm.group(1)
        m = re.match(r'^\s*(?:local\s+\w+\s*=\s*)?hl\.bind\((.*)\)\s*(?:--\s*(.*))?$', line)
        if not m:
            continue
        body, comment = m.group(1), (m.group(2) or "").strip()
        # split at the first comma outside quotes/parens
        depth, q, cut = 0, False, -1
        for i, ch in enumerate(body):
            if ch == '"':
                q = not q
            elif not q and ch in "({":
                depth += 1
            elif not q and ch in ")}":
                depth -= 1
            elif not q and depth == 0 and ch == ",":
                cut = i
                break
        if cut < 0:
            continue
        keys = resolve_keys(body[:cut])
        if keys is None:
            continue
        rest = body[cut + 1:]
        # drop trailing options table: , { mouse = true }
        rest = re.sub(r",\s*\{[^{}]*\}\s*$", "", rest.strip())
        indent = len(line) - len(line.lstrip())
        binds.append({"keys": keys, "action": describe(rest), "note": comment,
                      "submap": submap if indent > 0 and submap else ""})

    # workspace loops, summarised
    if re.search(r"for\s+i\s*=\s*1\s*,\s*10", src):
        binds.append({"keys": "SUPER + 1..0", "action": "focus workspace 1-10", "note": "", "submap": ""})
        binds.append({"keys": "SUPER + SHIFT + 1..0", "action": "move window to workspace 1-10", "note": "", "submap": ""})

    return binds


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    path = os.path.expanduser(args[0] if args else "~/.config/hypr/hyprland.lua")
    try:
        with open(path, encoding="utf-8") as fh:
            src = fh.read()
    except OSError:
        json.dump([], sys.stdout)
        return 0
    json.dump(parse_lua(src), sys.stdout, ensure_ascii=False)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
