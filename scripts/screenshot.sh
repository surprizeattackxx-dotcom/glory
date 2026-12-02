#!/bin/sh
# Screenshots into the clipboard (GLORY's screenshot island picks the image up): region | screen | window.
# Same job as Noctalia's screenshot-region / -fullscreen / -window. Exit 1 = cancelled.
mode="${1:-region}"
case "$mode" in
  region) geom=$(slurp -d -b 00000055 -c 89d0f5ff -w 2 </dev/null) || exit 1 ;;
  screen) mon=$(hyprctl monitors -j | python3 -c "import json,sys;print(next(m['name'] for m in json.load(sys.stdin) if m['focused']))") || exit 1
          grim -o "$mon" - | wl-copy -t image/png; exit 0 ;;
  window) geom=$(hyprctl activewindow -j | python3 -c "import json,sys;d=json.load(sys.stdin);print('%d,%d %dx%d'%(d['at'][0],d['at'][1],d['size'][0],d['size'][1]))") || exit 1 ;;
  *) exit 2 ;;
esac
grim -g "$geom" - | wl-copy -t image/png
