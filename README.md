# GLORY — a Quickshell shell for Hyprland

The wallpaper is a live procedural space scene; the shell is the glass in front of it, and its palette
comes from the scene (time of day), not from an image.

- Viewport: GLSL planet, moon, nebula, stars, drawn on the background layer of every output. All outputs
  sample one shared world, so the sky is continuous across the monitors. Frozen (zero GPU) whenever a tiled
  window covers the output.
- Dock-bar: workspace dots, running apps that swell on hover, tray, volume (scroll / click to mute), clock.
- Media: a now-playing chip in the dock (disc, title, artist, play/pause); click it for the player card that rises out of the dock and closes on any outside click.
- Wallpapers: the live scene or any image in ~/Pictures/wallpapers. Changing it plays a "colonies" transition (pixel cells eat through the old wallpaper with a warm edge, `shaders/wallfx.frag`) and the whole shell recolours from the new image (ColorQuantizer). Picker: tilted cards, Super+Ctrl+W.
- Pokemon team (scripts/poke.py + modules/team): six Pokemon levelled from your GitHub contributions (streak multiplies XP), evolving as they level; sprites and data from PokeAPI. Super+Ctrl+O opens the team; the leader walks along your active window's top edge (or the dock) and is click-through except for itself. Team editable: `python3 scripts/poke.py team charmander squirtle ...`.
- TV widgets: thin clock + the line being sung (synced lyrics from lrclib.net).
- Launcher: apps, calculator (`2*(3+4)`), `> command`.
- Overview: workspace cards with live window thumbnails.
- Session menu with hold-to-confirm ring. Volume OSD. Notification toasts (off until Noctalia stops owning the bus).

## Run
    scripts/build-shaders.sh          # needs /usr/lib/qt6/bin/qsb (qt6-shadertools)
    ln -s "$PWD" ~/.config/quickshell/glory
    qs -c glory                       # stop with: qs kill -c glory

Hyprland side: copy `hypr-glory.lua` next to `hyprland.lua`, then `require("glory")`. It holds the blur layer
rule and the binds (SUPER+CTRL+SPACE launcher, +TAB overview, +ESCAPE session).

## IPC
    qs -c glory ipc call launcher toggle | overview toggle | session toggle
    qs -c glory ipc call wall pick | scene | set /path/img.jpg
    qs -c glory ipc call team toggle | sync | walker true|false | leader 2
    qs -c glory ipc call scene hour 21.5     # preview a time of day; `scene live` to return
    qs -c glory ipc call glory notifications true   # own the notification bus (stop Noctalia's first)
    qs -c glory ipc call glory game true            # motion off
    qs -c glory ipc call viewport-HDMI-A-1 snap /tmp/x.png   # save the scene as a PNG

## Layout
    shell.qml            entry; which module goes on which monitor
    core/                Scene (time + mood), Theme (tokens), Motion (springs), Desk (shared state, monitor roles)
    shaders/space.frag   the scene; compiled to space.frag.qsb
    modules/             viewport bar island launcher overview session osd notifications
    services/            Audio, Media (MPRIS), Lyrics, Calc
    components/          Glass, Glyph, Hoverable, Divider
Monitor roles live in `core/Desk.qml` (`viewport` = TV, `helm`/`deck` = work monitors).
