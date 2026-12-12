#!/bin/sh
# Re-install the pacman packages a SteamOS update wipes (the root image is replaced; /home and /etc survive).
# Run in a terminal:  sudo sh ~/Projects/glory/scripts/restore-after-update.sh
# Needs network. Installs only what is missing. Hyprland and the NVIDIA driver are handled by their own installers, not here.
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
steamos-readonly disable
trap 'steamos-readonly enable' EXIT
pacman-key --init >/dev/null 2>&1 || true
pacman-key --populate archlinux holo >/dev/null 2>&1 || true
# gcc/make/patch survive the update on disk but are not in pacman's db, so base-devel is left out on purpose (it conflicts with them).
# leftover docs/man pages/translations from the old image make pacman abort with 'exists in filesystem'; overwrite only those
pacman -Sy --needed --noconfirm --overwrite '/usr/share/doc/*' --overwrite '/usr/share/man/*' --overwrite '/usr/share/icons/*' --overwrite '/usr/share/locale/*' \
  quickshell qt6-wayland grim slurp wl-clipboard kitty kitty-shell-integration rofi libva-nvidia-driver gparted \
  cmake meson ninja nlohmann-json hyprland-protocols glaze libuv libdwarf cpptrace cppdap rhash librsync \
  gtkmm3 glibmm libsigc++ cairomm pangomm atkmm xcb-imdkit libical python-tqdm qt6pas stb
echo "done. Then:  systemctl --user reset-failed glory.service && systemctl --user start glory.service"
