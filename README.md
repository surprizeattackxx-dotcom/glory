# GLORY — a Quickshell shell for Hyprland

A pill-shaped shell for Hyprland (Lua config, 0.56+) built with Quickshell 0.3. It runs **next to**
Noctalia: Noctalia keeps the top bar, GLORY lives on the bottom edge and owns the wallpaper.

The system jobs move over one at a time with `scripts/cutover.sh` (see below): notifications, the
polkit password prompts, the lock screen's suspend hook and the system tray can all be GLORY's, and
Noctalia's own versions switch off so only one of each runs. Noctalia's lock screen stays reachable
on SUPER+CTRL+L whatever the setting, and the whole handover reverses with `cutover.sh off`.

## The pill
Three black islands at the bottom of each work monitor: **workspaces | now playing + clock | system**.
The middle one morphs; the side ones ride its edges and stretch to it with a goo shader.

- **Left**: workspace circles with the apps open in each (or Pac-Man + ghosts), hover a workspace for
  live window previews, red privacy dot when something uses the mic / camera / screen.
- **Centre**: song (or the current synced lyric line) with a live audio wave, timers/stopwatches,
  shelf count, rolling-digit clock with a song-progress ring. Scroll it for pages: today · system.
- **Right**: volume, network (live speed while downloading), CPU/GPU/VRAM (hover: sparklines, network,
  animated weather), tray, weather, notes count, GitHub streak flame.
- **Outline gauge**: CPU / VRAM / RAM strokes trace the pill outline.
- **Beat**: bass hits bump the pill, flash its outline and send shockwave rings.
- **December**: snow and a Santa hat.

The centre pill turns into (ranked: panel > approval > done > song > splash > OSD > rest):
Spotlight · Control Center (media, toggles, sliders, per-app mixer, output picker) · Settings ·
Notes · Shelf · hover player with clickable synced lyrics · Claude Code permission prompt ·
timer-done flash · "what's this song" (Shazam) · device-connected / output / DND splashes · volume OSD.

## Spotlight prefixes
`25m` `1h30` `1:30` timer · `sw` stopwatch · `=` math, units, currency (qalc) · `:` emoji · `!` pacman ·
`#` keybinds (parsed from hyprland.lua) · `;` clipboard history · `+` note · `?` web · `>` terminal ·
app and window names.

## Wallpaper
Images from `~/Pictures/wallpapers` (or one of three procedural worlds — `shaders/space.frag`,
`aurora.frag`, `horizon.frag`) with an outline-first transition: the character is cut out (BiRefNet on
the CPU, cached in `~/.cache/glory/outlines`), traced, filled, then the background spreads. The shell
recolours from the image. Picker on SUPER+W: put a wallpaper on every screen, one screen, or span one
image across DP-1 + DP-2 (or all three); a Wallhaven tab searches and downloads straight onto a screen.

## Also
Pokemon team levelled from your GitHub contributions (`scripts/poke.py`, `modules/team`), overview,
session menu, TV clock + lyrics on the viewport monitor.

## Lock screen
`modules/lock` is a `WlSessionLock` surface on every monitor: clock, date, dots. `services/Lock.qml`
checks the password with PAM (`pam/password`, `auth required pam_unix.so` — nothing is stored) and
never guesses: a lock that cannot start PAM refuses to engage, and a prompt that never answers
releases after 8 seconds instead of trapping you. `~/.cache/glory/locked` is a marker, so restarting
the shell while locked locks again.

    SUPER+L           lock now (falls back to Noctalia's lock if the PAM config is missing)
    SUPER+CTRL+L      Noctalia's lock screen, kept as the backup
    Settings → Look   lock before sleep, lock when idle (inhibitors respected)

`lockPamDir` / `lockPam` point at the PAM service file (both empty-ish defaults = `pam/password`);
`lockTest` is off and exists only for `ipc call lock attempt <password>` against a throw-away config.

## Cutover
    scripts/cutover.sh on         notifications, polkit prompts, suspend-lock and the tray become GLORY's
    scripts/cutover.sh off        back to Noctalia (GLORY's switches off first)
    scripts/cutover.sh tray on|off   just the tray host
    scripts/cutover.sh status     who owns what right now

Only one bar may draw the tray icons, so `cutover.sh tray on` takes Noctalia's tray widget out of its bar
(`~/.local/state/noctalia/settings.toml`, `bar.default.end`, reloaded with `noctalia msg config-reload`).
The `org.kde.StatusNotifierWatcher` name itself stays wherever it is: any shell on the bus reads the
registered items and each item still serves its own DBusMenu, so GLORY lists and opens them either way.
Handing the name over by restarting the two shells is not done any more — stopping Noctalia makes some
apps drop their item (Discord only comes back on its own restart) and the next Noctalia start takes the
name back anyway.

Tray icons keep their app's own menu: right click (or left click on a menu-only icon) opens it as a
GLORY-drawn card from the app's DBusMenu entries (`modules/pill/TrayMenu.qml`). Qt's native platform
menu cannot attach to a layer-shell surface, so it is not used.

## Run
    scripts/build-shaders.sh                 # needs qt6-shadertools (qsb)
    ln -s "$PWD" ~/.config/quickshell/glory
    qs -c glory

Optional Python venv at `~/.local/share/glory/venv` (numpy, onnxruntime, shazamio, pillow) for the
audio wave, the outline cut-out and song recognition.

Monitor roles live in `core/Desk.qml`; which monitors get the pill is in Settings → Pill
(defaults: DP-1, DP-2; HDMI-A-1 is the viewport/TV).

## Hyprland binds (hl.dsp.global)
    glory:launcher  glory:control  glory:settings  glory:keys  glory:wallpaper  glory:overview  glory:team
    glory:clips     glory:shot

## IPC (examples)
    qs -c glory ipc call pill control | settings | open notes | close
    qs -c glory ipc call pill-DP-1 tray 1     # a tray item's menu by index (traystate to check)
    qs -c glory ipc call launcher search "#"
    qs -c glory ipc call timer start 25m
    qs -c glory ipc call recognize start
    qs -c glory ipc call notes add "text"
    qs -c glory ipc call approve allow | deny
    qs -c glory ipc call wall set /path/img.png
    qs -c glory ipc call wall setOn DP-1|HDMI-A-1|span2|span3 /path/img.png
    qs -c glory ipc call wall browse          # picker on the Wallhaven tab
    qs -c glory ipc call team toggle | sync
    qs -c glory ipc call clipboard list | copy "text" | clear
    qs -c glory ipc call glory clips | shot      # shot = region screenshot to the shelf
    qs -c glory ipc call lock lock | state      # lock is also SUPER+L

## Claude Code approvals
`scripts/glory-approve.py` is a `PermissionRequest` hook: when you're not in a terminal, Claude
Code's permission prompt shows up in the pill with Allow / Deny.

## Layout
    shell.qml        entry; which module goes on which monitor
    core/            Config (settings.json), Desk (shared state), Theme, Motion, Scene, Wall
    services/        Audio, Media, Lyrics, Stats, Wave, Island (layer ranking), Timers, Approvals,
                     Privacy, Events, Recognize, Notes, Shelf, Clipboard, Net, Calc, Poke,
                     Lock, Notifs (daemon), PolkitAuth
    modules/pill/    PillShell (the islands), PillBar, Spotlight, ControlCenter, Settings, …
    shaders/         space, aurora, horizon, outline.v4, wallfx, goo.v1
    scripts/         wave.py, recognize.py, keybinds.py, glory-approve.py, poke.py, poke-outline.py,
                     clipboard-watch.py, shot.sh, cutover.sh

## Settings
`~/.config/glory/settings.json`, saved as you change them (pill → Settings, or SUPER+SHIFT+comma).

## Credits
Ideas and looks from ChillPill-Shell, impasto, eqsh, ArchEclipse, Panacea, end-4/dots-hyprland,
caelestia, serpantinum, pocket-dots (outline shader, GPL-3.0, see `third_party/`).
GPL-3.0, see LICENSE.
