#!/bin/sh
# Colour picker: click a pixel on the screen, copy "#rrggbb" to the clipboard and print it.
# (hyprpicker isn't installed; slurp -p picks a point, grim reads that one pixel.)  Exit 1 = cancelled.
pt=$(slurp -p -b 00000033 </dev/null) || exit 1
[ -z "$pt" ] && exit 1
hex=$(grim -g "$pt" -t ppm - 2>/dev/null | tail -c 3 | od -An -tx1 | tr -d ' \n')
[ ${#hex} -ne 6 ] && exit 1
printf '#%s' "$hex" | wl-copy
printf '#%s\n' "$hex"
