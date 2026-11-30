#!/usr/bin/env bash
# Switch the live GLORY wallpaper and capture DP-2 frames into a contact sheet.
#   tests/outline-lab/live.sh IMAGE [OUT_DIR] [FRAMES]
set -uo pipefail
py="$HOME/.local/share/glory/venv/bin/python"
img=$(realpath "$1"); out=${2:-${TMPDIR:-/tmp}/outline-live}; n=${3:-16}
mkdir -p "$out"; rm -f "$out"/tf_*.png
s=$(date +%s%N)
qs -c glory ipc call wall set "$img"
for ((i = 0; i < n; i++)); do
    grim -o "${OUTLAB_SCREEN:-DP-2}" -s 0.2 "$out/tf_$(printf %02d "$i").png"
    echo -n "$(( ($(date +%s%N) - s) / 1000000 )) "
done
echo
"$py" - "$out" <<'EOF'
import glob, sys
from PIL import Image
d = sys.argv[1]
fs = sorted(glob.glob(d + "/tf_*.png")); W, H = 480, 270
o = Image.new("RGB", (4 * W, ((len(fs) + 3) // 4) * H))
for i, f in enumerate(fs):
    o.paste(Image.open(f).convert("RGB").resize((W, H)), ((i % 4) * W, (i // 4) * H))
o.save(d + "/contact.png"); print(d + "/contact.png")
EOF
