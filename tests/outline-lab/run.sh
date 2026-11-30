#!/usr/bin/env bash
# Render the outline transition at fixed t values and screenshot each step from
# the real compositor output into a contact sheet.
#   OUTLAB_SCREEN=DP-2 tests/outline-lab/run.sh OLD_IMAGE NEW_IMAGE [OUT_DIR]
# Shows a 1280x720 panel in the top-left of that output for a few seconds.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
py="$HOME/.local/share/glory/venv/bin/python"
screen=${OUTLAB_SCREEN:-WAYLAND-1}
old=$(realpath "$1"); new=$(realpath "$2")
out=${3:-${TMPDIR:-/tmp}/outline-lab}
mkdir -p "$out"; rm -f "$out"/f*.png "$out"/contact.png
read -r field line < <("$py" "$root/scripts/poke-outline.py" "$new") || true
[ -f "${field:-}" ] || { echo "no outline maps for $new"; exit 3; }

export OUTLAB_ROOT=$root OUTLAB_OLD=$old OUTLAB_NEW=$new OUTLAB_FIELD=$field OUTLAB_LINE=$line OUTLAB_SCREEN=$screen
qs -p "$here/shell.qml" >"$out/qs.log" 2>&1 &
qpid=$!
trap 'kill $qpid 2>/dev/null || true' EXIT
ipc() { qs -p "$here/shell.qml" ipc call outlab "$@" 2>/dev/null; }
for _ in $(seq 50); do [ "$(ipc ready || true)" = "true" ] && break; sleep 0.2; done
[ "$(ipc ready || true)" = "true" ] || { echo "lab never loaded"; tail -20 "$out/qs.log"; exit 1; }

read -r mx my < <(hyprctl monitors -j | jq -r --arg s "$screen" '.[]|select(.name==$s)|"\(.x) \(.y)"')
n=$(ipc count)
for ((i = 0; i < n; i++)); do
    ipc step "$i" >/dev/null
    sleep 0.35
    grim -g "${mx},${my} 1280x720" "$out/f$(printf %02d "$i").png"
done
ipc quit >/dev/null || true

"$py" - "$out" <<'EOF'
import glob, sys
from PIL import Image
d = sys.argv[1]
fs = sorted(glob.glob(d + "/f*.png"))
W, H = 640, 360
sheet = Image.new("RGB", (4 * W, ((len(fs) + 3) // 4) * H))
for i, f in enumerate(fs):
    sheet.paste(Image.open(f).convert("RGB").resize((W, H)), ((i % 4) * W, (i // 4) * H))
sheet.save(d + "/contact.png")
print(len(fs), "frames ->", d + "/contact.png")
EOF
