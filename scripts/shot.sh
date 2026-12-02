#!/bin/sh
# Region screenshot into ~/Pictures/Screenshots, copied to the clipboard.
# Prints the file path on success (services/Shelf.qml picks it up in GLORY).
set -e

dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots"
mkdir -p "$dir"
file="$dir/$(date +%Y-%m-%d_%H-%M-%S).png"

geom=$(slurp </dev/null) || exit 1
grim -g "$geom" "$file"
wl-copy < "$file"
printf '%s\n' "$file"
