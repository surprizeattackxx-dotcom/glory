#!/bin/sh
# Optional "liquid windows" (Guizzan/hyprliquid): a Hyprland plugin. NOT loaded by default.
#   hyprliquid.sh build     clone + build against the installed Hyprland headers (result: ~/.local/share/glory/plugins/)
#   hyprliquid.sh nested    try it inside a nested Hyprland window (safe: never touches your session)
#   hyprliquid.sh line      print the Lua lines to put in hyprland.lua (guarded: loads only if built for THIS Hyprland)
# A plugin is tied to the exact Hyprland version and a bad one crashes the session at login, so: rebuild after every
# Hyprland update, and never hot-load it. The guard below skips it whenever the version stamp doesn't match.
set -e
DIR="$HOME/.local/share/glory/plugins"; SRC="$HOME/.cache/glory/hyprliquid-src"
ver() { hyprctl version 2>/dev/null | sed -n 's/^Hyprland \([0-9.]*\).*/\1/p' | head -1; }
case "$1" in
  build)
    mkdir -p "$DIR" "$(dirname "$SRC")"
    [ -d "$SRC/.git" ] && git -C "$SRC" pull -q || git clone -q --depth 1 https://github.com/Guizzan/hyprliquid "$SRC"
    make -C "$SRC" -s OUT=hyprliquid-dev.so
    rm -f "$DIR/hyprliquid.so" && cp "$SRC/hyprliquid-dev.so" "$DIR/hyprliquid.so"   # new inode: safe under a running session
    ver > "$DIR/hyprliquid.stamp"
    echo "built for Hyprland $(cat "$DIR/hyprliquid.stamp") -> $DIR/hyprliquid.so" ;;
  nested)
    cfg=$(mktemp /tmp/hl-nested.XXXXXX.lua)
    sed "s#os.getenv(\"HOME\") .. \"[^\"]*\"#\"$DIR/hyprliquid.so\"#" "$SRC/test/hyprland.lua" > "$cfg"
    Hyprland -c "$cfg" ;;
  line)
    cat <<L
-- liquid windows (optional): loads only when built for the running Hyprland version.
-- (the version comes from `Hyprland --version`: `hyprctl` cannot answer while the config is still being read at startup)
do
  local dir = os.getenv("HOME") .. "/.local/share/glory/plugins/"
  local f = io.open(dir .. "hyprliquid.stamp"); local built = f and f:read("*l"); if f then f:close() end
  local p = io.popen("Hyprland --version 2>/dev/null"); local out = p and p:read("*a") or ""; if p then p:close() end
  if built and out:find("Hyprland " .. built:gsub("%.", "%%."), 1, false) then
    pcall(hl.plugin.load, dir .. "hyprliquid.so")
    for _, leaf in ipairs({ "workspaces", "windowsIn", "windowsOut", "windowsMove", "fadeIn", "fadeOut" }) do hl.animation({ leaf = leaf, enabled = false }) end
  end
end
L
    ;;
  *) echo "usage: hyprliquid.sh build|nested|line"; exit 2 ;;
esac
