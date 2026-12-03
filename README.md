<div align="center">

# GLORY

**A standalone, pill-shaped desktop shell for Hyprland (0.56+ / Hyprlua) built with Quickshell.**

![Pill Bar](assets/bar.png)

</div>

---

## Screenshots

| Control Center | Settings |
| :---: | :---: |
| ![Control Center](assets/control-center.png) | ![Settings](assets/settings.png) |

| Display Manager (Drag & Snap) |
| :---: |
| ![Displays](assets/monitors.png) |

---

## Highlights

- **Three Morphing Pill Islands**:
  - **Left**: Workspace circles (or Pac-Man + ghosts) with live hover window previews, per-window taskbar with right-click menu (move to monitor/workspace, float, pin, close), and privacy indicator dot.
  - **Center**: Now playing + synced lyrics + live audio wave, pixel-art cat companion (`PillPet`) that bops to bass kicks, alerts on notifications, and naps in DND/Focus, live Discord voice call chip, timers, Steam download progress, file shelf, and rolling clock with song-progress ring.
  - **Right**: Volume, external monitor brightness (`ddcutil`), KDE Connect phone battery/ping/clipboard, ADB TV remote, network/speed, CPU/GPU/VRAM stats hover card, system tray with native GLORY-drawn DBusMenu popups, weather chip with animated 3-day forecast hover card, notes, updates/failed-units badge, and notification center bell.
- **11 Skins & 31+ Palettes**:
  - Skins: `Chill`, `Prism` (cursor-following edge light), `Holo` (scanline HUD shader + corner brackets), `Frost`, `Vapor`, `CRT`, `Obsidian`, `Liquid` (live glass refraction), `Glass`, `Neon`, and `Block`.
  - **iOS Liquid Glass Control Center** (`ccLiquid`) with frosted glass squircles, diagonal specular sheen, and capsule sliders.
  - **Built-in Theme Engine** (`scripts/apply-palette.py`): Pushes palettes to GTK 3/4, Kitty, Hyprland, dynamic Xcursor (`glory-cursor-{a,b}`), btop, Alacritty, Fuzzel, Cava, Fish, Fastfetch, Qt5ct/Qt6ct, Discord (in-place BetterDiscord/Vencord hot-reload), Brave, Steam, Obsidian, and community templates.
- **Spotlight & Hex Launcher**:
  - List or honeycomb hex grid (`Super + Space`) with frecency ranking and prefixes: `25m` / `sw` (timers/stopwatch), `=` (qalc math/units/currency), `:` (bundled emoji), `;` (clipboard history), `!` (pacman), `#` (parsed Hyprland keybinds), `+` (quick notes), `@` (Ask Claude), `?` (web), `>` (terminal), plus built-in commands (`displays`, `net`, `tv`, `tuner`, `lock`, `caffeine`, `night`, `color`, `shazam`, `rec`).
- **Hyprland 0.56 Display Manager (`PillMonitors`)**:
  - Visual drag-to-arrange monitor map with magnetic edge snapping, plus resolution, refresh rate, scale, rotation/flip, position, VRR, 8/10-bit depth, HDR/color management, SDR tuning, mirror, enable/disable, and TV viewport assignment.
- **Depth Wallpapers & Draggable Desktop Widgets**:
  - Local wallpapers (`~/Pictures/wallpapers`) + Wallhaven browser + 5 procedural GLSL worlds (`space`, `aurora`, `horizon`, `cyber`, `orbital`) with character-cutout outline transitions, depth clock, ambient weather, and bass-reactive visualizer behind the subject.
  - Draggable desktop widgets (Clock, Weather, System stats, Media, Audio visualizer, walking Pixel Cat) on work monitors, plus a hot-edge floating quick-actions drawer.
- **Standalone System Ownership**:
  - Native `org.freedesktop.Notifications` daemon (with action buttons, DND, quiet hours, history), Polkit authentication agent (`PolkitAuth`), `WlSessionLock` + PAM lock screen (with suspend/idle lock and optional festive snowfall), EasyEffects audio tuner, region/screen recorder, screenshot annotation + OCR, and holiday mode (`auto` in December).

---

## Installation

### Requirements
- **Hyprland 0.56+** (Lua config / `hyprctl eval`)
- **Quickshell** (`qs`) + **Qt6** (`qt6-shadertools` for `qsb`)
- **Python 3** (stdlib covers core scripts; optional venv at `~/.local/share/glory/venv` with `pillow`, `numpy`, `onnxruntime`, `shazamio`, `python-dateutil` for wallpaper outlines, audio wave, Shazam, and iCal)
- Optional tools: `wl-clipboard`, `grim`, `slurp`, `ddcutil`, `adb`, `hyprsunset`, `tesseract`, `qalc`, `easyeffects`, `qdbus6`

### Setup

```bash
git clone https://github.com/surprizeattackxx-dotcom/glory.git ~/Projects/glory
cd ~/Projects/glory
scripts/build-shaders.sh
ln -s "$PWD" ~/.config/quickshell/glory
qs -c glory
```

Run the built-in health check and test suite anytime:

```bash
bash scripts/doctor.sh
./tests/check.sh
```

---

## Keybinds (`hl.dsp.global`)

Bind these in `~/.config/hypr/hyprland.lua` using `hl.dsp.global("<name>")`:

| Shortcut | Action |
| :--- | :--- |
| `glory:launcher` | Spotlight / Hex launcher (`Super + Space` / `Super + R`) |
| `glory:control` | Control Center (`Super + Z` / `Super + S`) |
| `glory:settings` | Settings (`Super + ,`) |
| `glory:wallpaper` | Wallpaper & procedural world picker (`Super + W`) |
| `glory:overview` | Live workspace overview |
| `glory:lock` | PAM Lock Screen (`Super + L`) |
| `glory:session` | Session menu (`Super + Shift + E`) |
| `glory:clips` | Clipboard history (`Super + Shift + V`) |
| `glory:shot` | Region screenshot + annotate (`Super + Shift + S`) |
| `glory:ocr` | Screen OCR (`Super + Shift + T`) |
| `glory:keys` | Keybind cheatsheet (`Super + /`) |
| `glory:notifs` | Notification center (`Super + Alt + N`) |
| `glory:calendar` | Calendar (`Super + Alt + C`) |
| `glory:tuner` | EasyEffects audio tuner (`Super + Alt + E`) |
| `glory:focus` | Focus mode (`Super + Alt + F`) |

---

## IPC Examples

```bash
qs -c glory ipc call pill control | settings | open monitors | open net | close
qs -c glory ipc call palette set "Aether"
qs -c glory ipc call palette apply
qs -c glory ipc call launcher search "#"
qs -c glory ipc call timer start 25m
qs -c glory ipc call wall browse
qs -c glory ipc call lock lock
qs -c glory ipc call net state
```

---

## Project Layout

```text
shell.qml        Entry point & monitor mounting
core/            Config, Desk, Theme, Motion, Scene, Wall, palettes.json, emoji.json
components/      HoloHud, PillPet, ChromeEdge, Refraction, FrostFill, WavyProgress, WeatherArt
services/        Audio, Media, Lyrics, Stats, Wave, Notifs, Lock, PolkitAuth, ThemeSync,
                 DiscordCall, Net, Brightness, Phone, TvRemote, Eq, Rec, Shots, Cal, Focus, ...
modules/         pill/, viewport/, wallpaper/, lock/, overview/, session/, frame/, edge/, shot/, team/
scripts/         apply-palette.py, palettes.py, recolor-cursor.py, doctor.sh, cutover.sh, ...
shaders/         15 compiled Qt6 GLSL fragment shaders (.frag + .frag.qsb)
templates/       Built-in app theme templates (btop, alacritty, fuzzel, cava, fish, fastfetch, qtct)
tests/           check.sh & test_scripts.py (unit tests, syntax checks, shader & QML verification)
```

---

## Credits & Inspiration

Built from scratch with ideas inspired by **ChillPill-Shell**, **impasto**, **eqsh**, **ArchEclipse**, **Panacea**, **end-4 / illogical-impulse**, **caelestia-shell**, **pocket-dots**, **ActivSpot**, **serpantinum**, **shiori-shell**, and **ii-lacuna**.

Licensed under **GPL-3.0** — see [LICENSE](LICENSE).
