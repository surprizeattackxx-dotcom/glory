#!/bin/sh
# Log out of the Hyprland session without hanging.
#
# Plain `hyprctl dispatch exit` quits the compositor and then logind has to kill every process still in the session (browsers, Electron apps,
# Xwayland). One that ignores the polite signal makes it wait out its stop timeout, which looks like a frozen screen. So: stop the shell,
# close windows politely, exit Hyprland (forcing it if needed), then SIGKILL whatever is left in the session so SDDM can move on.
# Every step is logged to ~/.local/state/glory-logout.log. GLORY_LOGOUT_DRY=1 logs what it would do and does nothing.
#
# GLORY starts this through `systemd-run --user`, so it is not inside the session it is tearing down.
LOG="$HOME/.local/state/glory-logout.log"
DRY="${GLORY_LOGOUT_DRY:-0}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
mkdir -p "$(dirname "$LOG")"
say() { printf '%s %s\n' "$(date +%T)" "$*" >> "$LOG"; }
run() { if [ "$DRY" = 1 ]; then say "(dry) $*"; else "$@" >> "$LOG" 2>&1; fi; }

HPID=$(pgrep -xo Hyprland)
# the previous session's instance directory can still be there: pick the one whose lock file holds the running Hyprland's PID
SIG=""
for d in "$XDG_RUNTIME_DIR"/hypr/*/; do
  [ -n "$HPID" ] && [ "$(head -1 "$d/hyprland.lock" 2>/dev/null)" = "$HPID" ] && SIG=$(basename "$d")
done
[ -z "$SIG" ] && SIG=$(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null | head -1)
export HYPRLAND_INSTANCE_SIGNATURE="$SIG"
SID=$(loginctl list-sessions --no-legend 2>/dev/null | awk '$4=="seat0"{print $1; exit}')
say "logout start: dry=$DRY session=$SID hyprland=$HPID signature=$SIG"
[ -z "$HPID" ] && { say "no Hyprland process; going straight to session cleanup"; }

# 1. the shell would otherwise restart itself against a socket that is about to disappear
run systemctl --user stop glory.service

# 2. ask every window to close, give them a few seconds
if [ -n "$HPID" ]; then
  for a in $(hyprctl clients -j 2>/dev/null | python3 -c 'import json,sys
for c in json.load(sys.stdin): print(c["address"])' 2>/dev/null); do
    run hyprctl dispatch "hl.dsp.window.close({ window = 'address:$a' })"
  done
  if [ "$DRY" != 1 ]; then
    for i in 1 2 3 4 5 6 7 8; do
      n=$(hyprctl clients -j 2>/dev/null | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))' 2>/dev/null || echo 0)
      [ "$n" = 0 ] && break
      sleep 0.5
    done
    say "windows still open after polite close: ${n:-?}"
  fi

  # 3. exit Hyprland; force it if it does not go
  run hyprctl dispatch 'hl.dsp.exit()'
  if [ "$DRY" != 1 ]; then
    for i in 1 2 3 4 5 6 7 8; do pgrep -x Hyprland >/dev/null || break; sleep 0.5; done
    if pgrep -x Hyprland >/dev/null; then say "Hyprland did not exit: TERM"; kill -TERM "$HPID"; sleep 2; fi
    if pgrep -x Hyprland >/dev/null; then say "still there: KILL"; kill -KILL "$HPID"; fi
    pgrep -x Hyprland >/dev/null && say "Hyprland STILL running" || say "Hyprland gone"
  fi
fi

# 4. whatever is left in the session is killed now, instead of after logind's stop timeout
if [ -n "$SID" ]; then
  if [ "$DRY" != 1 ]; then
    say "processes left in the session:"; loginctl session-status "$SID" 2>/dev/null | sed -n '/CGroup/,$p' | head -25 >> "$LOG"
  fi
  run loginctl kill-session "$SID" --signal=SIGKILL
  run loginctl terminate-session "$SID"
fi
say "logout done"
