#!/bin/sh
# Hand the "system" jobs from Noctalia to GLORY, or back. Noctalia stays installed either way.
#   cutover.sh on      notifications + polkit prompts become GLORY's (Noctalia's daemon and agent switch off)
#   cutover.sh off     back to Noctalia (GLORY's switch off first, then Noctalia's on)
#   cutover.sh status
# Noctalia's side is two lines in ~/.config/noctalia/steamos-pure-shell.toml ([notification] enable_daemon,
# [shell] polkit_agent), applied with `noctalia msg config-reload` + `config-set`; GLORY's side is Config ownNotifs / ownPolkit.
set -e
TOML="$HOME/.config/noctalia/steamos-pure-shell.toml"
BAK="$TOML.bak-before-glory-cutover"
q() { qs -c glory ipc call "$@"; }

setkey() {   # setkey SECTION KEY VALUE  (adds the section/key when missing)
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

case "$1" in
  on)
    [ -f "$BAK" ] || cp "$TOML" "$BAK"
    setkey notification enable_daemon false
    setkey shell polkit_agent false
    noctalia msg config-reload
    noctalia msg config-set shell.polkit_agent false     # Noctalia's own settings file outranks the dotfile for this key
    sleep 2
    q config set ownNotifs true >/dev/null
    q config set ownPolkit false >/dev/null; sleep 1     # (re)create GLORY's agent now that the slot is free
    q config set ownPolkit true >/dev/null
    echo "GLORY now owns notifications and polkit prompts"
    ;;
  off)
    q config set ownNotifs false >/dev/null
    q config set ownPolkit false >/dev/null
    sleep 1
    setkey notification enable_daemon true
    setkey shell polkit_agent true
    noctalia msg config-reload
    noctalia msg config-set shell.polkit_agent true
    echo "Noctalia owns notifications and polkit prompts again"
    ;;
  status)
    echo "glory:    ownNotifs=$(q config get ownNotifs) ownPolkit=$(q config get ownPolkit)"
    echo "noctalia: enable_daemon=$(noctalia msg config-get notification.enable_daemon 2>&1) polkit_agent=$(noctalia msg config-get shell.polkit_agent 2>&1)"
    echo "owner of org.freedesktop.Notifications: $(busctl --user status org.freedesktop.Notifications 2>/dev/null | grep -E '^(PID|Comm)' | tr '\n' ' ')"
    ;;
  *) echo "usage: cutover.sh on|off|status"; exit 2 ;;
esac
