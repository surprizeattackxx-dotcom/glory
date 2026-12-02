#!/usr/bin/env python3
"""Screen recorder for GLORY: GPU Screen Recorder (Flatpak) through the desktop portal, one monitor.

  rec.py start MONITOR [region|screen]   record until `rec.py stop` (or SIGTERM / the parent dying)
  rec.py stop                            ask the running recorder to finish

`region` lets you drag a box (slurp); the whole monitor is recorded and the box is cut out when you stop
(GPU re-encode, audio copied). Prints one word per line for the shell: selecting, recording, finishing,
saved <path>, cancelled, error <why>. The portal remembers the monitor choice in ~/.local/share/glory/gsr-portal-token
(first run only asks once; xdph.conf needs  screencopy { allow_token_by_default = true }).
"""
import ctypes
import datetime
import json
import os
import signal
import subprocess
import sys
import time

APP = "com.dec05eba.gpu_screen_recorder"
HOME = os.path.expanduser("~")
TOKEN = HOME + "/.local/share/glory/gsr-portal-token"
OUT_DIR = HOME + "/Videos/Recordings"
PIDFILE = HOME + "/.cache/glory/rec.pid"


def say(*a):
    print(*a, flush=True)


def monitor(name):
    mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True).stdout)
    return next((m for m in mons if m["name"] == name), None)


def pick_region(mon):
    fixed = os.environ.get("REC_REGION")                      # "x y w h" in layout coordinates, for tests
    if fixed:
        r = subprocess.CompletedProcess([], 0, fixed, "")
    else:
        r = subprocess.run(["slurp", "-d", "-b", "00000055", "-c", "ff5f6dff", "-w", "2", "-f", "%x %y %w %h"],
                           capture_output=True, text=True, stdin=subprocess.DEVNULL)   # an open stdin pipe makes slurp wait for a region list
    if r.returncode != 0 or not r.stdout.strip():
        return None
    x, y, w, h = (int(v) for v in r.stdout.split())
    s = mon["scale"]
    # logical layout coordinates -> this monitor's pixels, clamped, even sizes (h264)
    px, py = round((x - mon["x"]) * s), round((y - mon["y"]) * s)
    pw, ph = round(w * s), round(h * s)
    px, py = max(0, px), max(0, py)
    pw, ph = min(pw, mon["width"] - px), min(ph, mon["height"] - py)
    pw, ph = pw - pw % 2, ph - ph % 2
    return (px, py, pw, ph) if pw >= 64 and ph >= 64 else False


def recorders(match=None):
    """pids of the recorder inside the Flatpak sandbox (a signal to `flatpak run` never reaches it)."""
    out = []
    for d in os.listdir("/proc"):
        if not d.isdigit():
            continue
        try:
            if open(f"/proc/{d}/comm").read().strip() != "gpu-screen-reco":
                continue
            cmd = open(f"/proc/{d}/cmdline").read()
        except OSError:
            continue
        if TOKEN in cmd and (match is None or match in cmd):
            out.append(int(d))
    return out


def signal_all(pids, sig):
    for pid in pids:
        try:
            os.kill(pid, sig)
        except OSError:
            pass


def stop():
    subprocess.run(["pkill", "-x", "slurp"])                  # still choosing the area: cancel the picker
    try:
        pid = int(open(PIDFILE).read())
        os.kill(pid, signal.SIGINT)
        return 0
    except (OSError, ValueError):
        return 1


def main():
    if len(sys.argv) >= 2 and sys.argv[1] == "stop":
        return stop()
    if len(sys.argv) < 3 or sys.argv[1] != "start":
        say("error usage")
        return 2
    mon_name, mode = sys.argv[2], (sys.argv[3] if len(sys.argv) > 3 else "region")
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGINT)          # parent died -> finish the recording cleanly
    except Exception:
        pass
    signal_all(recorders(), signal.SIGINT)                    # a recorder left over from a crash would block the portal
    mon = monitor(mon_name)
    if not mon:
        say("error monitor " + mon_name + " not found")
        return 1
    crop = None
    if mode == "region":
        say("selecting")
        crop = pick_region(mon)
        if crop is None:
            say("cancelled")
            return 0
        if crop is False:
            say("error that box is too small, or not on " + mon_name)
            return 1
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(os.path.dirname(PIDFILE), exist_ok=True)
    ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    final = f"{OUT_DIR}/Recording-{ts}.mp4"
    raw = f"{OUT_DIR}/.raw-{ts}.mp4" if crop else final
    open(PIDFILE, "w").write(str(os.getpid()))

    stopping = []
    signal.signal(signal.SIGINT, lambda *_: stopping.append(1))
    signal.signal(signal.SIGTERM, lambda *_: stopping.append(1))

    gsr = subprocess.Popen(
        ["flatpak", "run", "--command=gpu-screen-recorder", APP, "-w", "portal", "-restore-portal-session", "yes",
         "-portal-session-token-filepath", TOKEN, "-f", "60", "-q", "very_high", "-a", "default_output",
         "-cursor", "yes", "-o", raw],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, preexec_fn=lambda: signal.signal(signal.SIGINT, signal.SIG_DFL))
    os.set_blocking(gsr.stdout.fileno(), False)
    started, tail = False, []
    while gsr.poll() is None:
        try:
            line = gsr.stdout.readline()
        except Exception:
            line = ""
        if line:
            tail = (tail + [line.strip()])[-6:]
            if not started and "streaming" in line:
                started = True
                say("recording")
        else:
            time.sleep(0.1)
        if stopping:
            say("finishing")
            signal_all(recorders(raw), signal.SIGINT)
            try:
                gsr.wait(timeout=25)
            except subprocess.TimeoutExpired:
                signal_all(recorders(raw), signal.SIGKILL)
                gsr.kill()
            break
    try:
        os.remove(PIDFILE)
    except OSError:
        pass
    if not os.path.exists(raw) or os.path.getsize(raw) < 2048:
        say("error recorder failed: " + (tail[-1] if tail else "no output"))
        return 1
    if crop:
        x, y, w, h = crop
        say("finishing")
        for enc in (["-c:v", "h264_nvenc", "-preset", "p5", "-cq", "20"], ["-c:v", "libx264", "-preset", "veryfast", "-crf", "20"]):
            r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-vf", f"crop={w}:{h}:{x}:{y}", *enc,
                                "-c:a", "copy", "-movflags", "+faststart", final], capture_output=True)
            if r.returncode == 0:
                break
        else:
            say("error crop failed; the full recording is kept at " + raw)
            return 1
        os.remove(raw)
    say("saved " + final)
    return 0


if __name__ == "__main__":
    sys.exit(main())
