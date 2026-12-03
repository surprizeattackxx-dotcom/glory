#!/bin/sh
# Hand the "system" jobs from Noctalia to GLORY, or back. Noctalia stays installed either way.
#   cutover.sh on      notifications, polkit prompts, suspend-lock and the tray host become GLORY's
#   cutover.sh off     back to Noctalia (GLORY's switches off first, then Noctalia's on)
#   cutover.sh tray on|off   only the tray host (handy on its own)
#   cutover.sh status
# Noctalia's side is a few lines in ~/.config/noctalia/steamos-pure-shell.toml ([notification] enable_daemon,
# [shell] polkit_agent, [lockscreen] lock_before_suspend), applied with `noctalia msg config-reload` + `config-set`;
# GLORY's side is Config ownNotifs / ownPolkit / lockOnSuspend.
# The tray has no switch of its own on either side: GLORY always shows the icons, so the only thing to flip is
# Noctalia's tray widget in ~/.local/state/noctalia/settings.toml (bar.default.end). Noctalia holds
# org.kde.StatusNotifierWatcher and keeps it; that is fine, see tray_to_glory.
set -e
TOML="$HOME/.config/noctalia/steamos-pure-shell.toml"
BAK="$TOML.bak-before-glory-cutover"
STATE="$HOME/.local/state/noctalia/settings.toml"
q() { qs -c glory ipc call "$@"; }
NOCTALIA="$(command -v noctalia || echo "$HOME/.local/bin/noctalia")"
noctalia_msg() { [ -x "$NOCTALIA" ] && "$NOCTALIA" msg "$@" || true; }
noctalia_get() { [ -x "$NOCTALIA" ] && "$NOCTALIA" msg config-get "$1" 2>/dev/null || echo "stopped"; }

setkey() {   # setkey SECTION KEY VALUE  (adds the section/key when missing)
[ -f "$TOML" ] || return 0
python3 - "$TOML" "$1" "$2" "$3" <<'PY'
import re, sys
path, section, key, val = sys.argv[1:5]
lines = open(path).read().split("\n")
out, in_sec, done, seen = [], False, False, False
for l in lines:
    m = re.match(r"^\[(.+)\]\s*$", l)
    if m:
        if in_sec and not done:
            out.append(f"{key} = {val}"); done = True
        in_sec = (m.group(1) == section); seen = seen or in_sec
    elif in_sec and re.match(rf"^{key}\s*=", l):
        l = f"{key} = {val}"; done = True
    out.append(l)
if in_sec and not done:
    out.append(f"{key} = {val}"); done = True
if not seen:
    out += ["", f"[{section}]", f"{key} = {val}"]
open(path, "w").write("\n".join(out))
PY
}

bar_tray() {   # bar_tray on|off  — put Noctalia's tray widget back in its bar or take it out
[ -f "$STATE" ] || return 0
python3 - "$STATE" "$1" <<'PY'
import re, sys
path, mode = sys.argv[1:3]
lines = open(path).read().split("\n")
out, section = [], False
i = 0
while i < len(lines):
    l = lines[i]
    m = re.match(r"^\[(.+)\]\s*$", l)
    if m:
        section = m.group(1).startswith("bar.")
    if section and re.match(r"^(start|end)\s*=\s*\[.*\]\s*$", l):
        # single-line array: edit in place (only `end` on insert: `start` is the launcher side)
        is_end = l.lstrip().startswith("end")
        body = l[l.index("[") + 1:l.rindex("]")]
        items = [x.strip() for x in body.split(",") if x.strip()]
        want = any(x.strip('"\'') == "tray" for x in items)
        if mode == "off" and want:
            items = [x for x in items if x.strip('"\'') != "tray"]
        elif mode == "on" and is_end and not want:
            items.insert(1, '"tray"')
        out.append(l[:l.index("[")] + "[ " + ", ".join(items) + " ]")
        i += 1
        continue
    if section and re.match(r"^(start|end)\s*=\s*\[\s*$", l):
        is_end = l.lstrip().startswith("end")
        opening = l
        body, i = [], i + 1
        while i < len(lines) and not lines[i].strip().startswith("]"):
            body.append(lines[i]); i += 1
        entries = [x for x in body if x.strip()]
        want = any(re.search(r'"tray"', x) for x in entries)
        if mode == "off":
            entries = [x for x in entries if not re.search(r'"tray"', x)]
        elif is_end and not want:
            at = next((n + 1 for n, x in enumerate(entries) if '"media"' in x), len(entries))
            entries.insert(at, '    "tray",')
        out.append(opening); out.extend(entries)
        if i < len(lines):
            out.append(lines[i]); i += 1
        continue
    out.append(l)
    i += 1
open(path, "w").write("\n".join(out))
PY
noctalia_msg config-reload >/dev/null 2>&1
}

tray_pid() { busctl --user status org.kde.StatusNotifierWatcher 2>/dev/null | sed -n 's/^PID=//p'; }
tray_owner() { p=$(tray_pid); [ -n "$p" ] && ps -o comm= -p "$p" 2>/dev/null || echo none; }

# The watcher host does not have to change: whoever holds org.kde.StatusNotifierWatcher, every shell on the
# bus reads RegisteredStatusNotifierItems and each item still serves its own DBusMenu, so GLORY's pill lists
# and opens the icons either way. What matters is that only one bar draws them. Restarting the two shells to
# hand the name over is NOT worth it: stopping Noctalia drops some apps' items (Discord never re-registers
# until it is restarted itself), and the next Noctalia restart would take the name back anyway.
tray_to_glory() {
  bar_tray off
  echo "tray: GLORY's pill lists the icons, Noctalia's bar widget is out (watcher held by $(tray_owner))"
}

tray_to_noctalia() {
  bar_tray on
  echo "tray: back in Noctalia's bar (watcher held by $(tray_owner))"
}

case "$1" in
  on)
    if [ -f "$TOML" ] && [ ! -f "$BAK" ]; then
      cp "$TOML" "$BAK"
    fi
    setkey notification enable_daemon false
    setkey shell polkit_agent false
    setkey lockscreen lock_before_suspend false    # GLORY locks on suspend now
    noctalia_msg config-reload >/dev/null 2>&1
    noctalia_msg config-set shell.polkit_agent false >/dev/null 2>&1     # Noctalia's own settings file outranks the dotfile for these
    noctalia_msg config-set lockscreen.lock_before_suspend false >/dev/null 2>&1
    sleep 2
    q config set ownNotifs true >/dev/null
    q config set ownPolkit false >/dev/null; sleep 1     # (re)create GLORY's agent now that the slot is free
    q config set ownPolkit true >/dev/null
    q config set lockOnSuspend true >/dev/null
    q config set ownTheme true >/dev/null
    q config set dndAuto true >/dev/null
    q config set hideNoctaliaOsd true >/dev/null
    q palette apply >/dev/null 2>&1 || true
    tray_to_glory
    noctalia_msg bar-hide >/dev/null 2>&1
    echo "GLORY owns notifications, polkit prompts, suspend-lock, themes, quiet-hours, tray and bar"
    ;;
  off)
    q config set ownNotifs false >/dev/null
    q config set ownPolkit false >/dev/null
    q config set lockOnSuspend false >/dev/null
    q config set ownTheme false >/dev/null
    q config set dndAuto false >/dev/null
    q config set hideNoctaliaOsd false >/dev/null
    sleep 1
    setkey notification enable_daemon true
    setkey shell polkit_agent true
    setkey lockscreen lock_before_suspend true
    noctalia_msg config-reload >/dev/null 2>&1
    noctalia_msg config-set shell.polkit_agent true >/dev/null 2>&1
    noctalia_msg config-set lockscreen.lock_before_suspend true >/dev/null 2>&1
    noctalia_msg bar-show >/dev/null 2>&1
    tray_to_noctalia
    echo "Noctalia owns notifications, polkit prompts, suspend-lock, bar and tray again"
    ;;
  tray)
    case "$2" in
      on)  tray_to_glory ;;
      off) tray_to_noctalia ;;
      *) echo "usage: cutover.sh tray on|off"; exit 2 ;;
    esac
    ;;
  bar)
    case "$2" in
      on)  noctalia_msg bar-hide >/dev/null 2>&1 ;;
      off) noctalia_msg bar-show >/dev/null 2>&1 ;;
      *) echo "usage: cutover.sh bar on|off (on = GLORY only, hides Noctalia's bar)"; exit 2 ;;
    esac
    ;;
  status)
    echo "glory:    ownNotifs=$(q config get ownNotifs 2>/dev/null || echo '?') ownPolkit=$(q config get ownPolkit 2>/dev/null || echo '?') lockOnSuspend=$(q config get lockOnSuspend 2>/dev/null || echo '?') ownTheme=$(q config get ownTheme 2>/dev/null || echo '?') dndAuto=$(q config get dndAuto 2>/dev/null || echo '?') hideNoctaliaOsd=$(q config get hideNoctaliaOsd 2>/dev/null || echo '?')"
    echo "noctalia: enable_daemon=$(noctalia_get notification.enable_daemon) polkit_agent=$(noctalia_get shell.polkit_agent) lock_before_suspend=$(noctalia_get lockscreen.lock_before_suspend)"
    echo "owner of org.freedesktop.Notifications: $(busctl --user status org.freedesktop.Notifications 2>/dev/null | grep -E '^(PID|Comm)' | tr '\n' ' ' || true)"
    echo "tray watcher: held by $(tray_owner) (either shell draws GLORY's icons; see tray_to_glory)"
    ;;
  *) echo "usage: cutover.sh on|off|tray on|off|bar on|off|status"; exit 2 ;;
esac
