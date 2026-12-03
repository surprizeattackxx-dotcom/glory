#!/usr/bin/env python3
"""Watch Steam's download state and stream it as one JSON object per line (services/Steam.qml).

Steam keeps an appmanifest_<id>.acf per game in each library's steamapps/ folder and rewrites it while it
downloads (BytesDownloaded / BytesToDownload, then BytesStaged / BytesToStage while installing).
A game counts as downloading when its manifest says an update is pending/running (not paused) AND something
moved recently: the byte counters, the manifest file, or the steamapps/downloading/<id> folder.

Line: {"items":[{appid,name,phase,got,total,speed,eta}], "started":[names], "done":[names]}
Written on every poll (so a dead reader is noticed through the broken pipe). Standard library only.
STEAMDL_DIRS (colon separated steamapps folders) overrides the library discovery, for tests.
"""
import ctypes
import json
import os
import re
import signal
import sys
import time

POLL = 2.0
FRESH = 20.0          # seconds of "something moved" that still counts as downloading
F_UPDATE_REQUIRED, F_UPDATE_RUNNING, F_UPDATE_PAUSED, F_UPDATE_STARTED = 2, 256, 512, 1024


def libraries():
    env = os.environ.get("STEAMDL_DIRS")
    if env:
        return [d for d in env.split(":") if d]
    home = os.path.expanduser("~")
    roots = [home + "/.local/share/Steam", home + "/.steam/steam"]
    found = []
    for r in roots:
        vdf = r + "/steamapps/libraryfolders.vdf"
        if os.path.exists(vdf):
            try:
                found += re.findall(r'"path"\s+"([^"]+)"', open(vdf, errors="ignore").read())
            except OSError:
                pass
            found.append(r)
    out, seen = [], set()
    for p in found:
        d = os.path.realpath(p + "/steamapps")
        if d not in seen and os.path.isdir(d):
            seen.add(d)
            out.append(d)
    return out


def field(text, key, default: object = 0):
    m = re.search(r'"%s"\s+"([^"]*)"' % key, text)
    if not m:
        return default
    try:
        return int(m.group(1))
    except ValueError:
        return m.group(1)


def mtime(path):
    try:
        return os.stat(path).st_mtime
    except OSError:
        return 0.0


def newest_in(path):
    best = mtime(path)
    try:
        for e in os.scandir(path):
            best = max(best, e.stat().st_mtime)
    except OSError:
        pass
    return best


def main():
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)       # die with the parent
    except Exception:
        pass
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    prev = {}          # appid -> (time, bytes)
    speed = {}         # appid -> smoothed bytes/s
    active = {}        # appid -> name, for started / done events
    while True:
        now = time.time()
        items, seen, installed = [], set(), set()
        for lib in libraries():
            try:
                names = os.listdir(lib)
            except OSError:
                continue
            for fn in names:
                m = re.fullmatch(r"appmanifest_(\d+)\.acf", fn)
                if not m:
                    continue
                appid = m.group(1)
                path = lib + "/" + fn
                try:
                    text = open(path, errors="ignore").read()
                except OSError:
                    continue
                flags = field(text, "StateFlags")
                if not isinstance(flags, int):
                    flags = 0
                name = field(text, "name", appid)
                to_dl = field(text, "BytesToDownload")
                dl = field(text, "BytesDownloaded")
                to_st = field(text, "BytesToStage")
                st = field(text, "BytesStaged")
                to_dl = to_dl if isinstance(to_dl, int) else 0
                dl = dl if isinstance(dl, int) else 0
                to_st = to_st if isinstance(to_st, int) else 0
                st = st if isinstance(st, int) else 0
                pending = bool(flags & (F_UPDATE_REQUIRED | F_UPDATE_RUNNING | F_UPDATE_STARTED)) and not flags & F_UPDATE_PAUSED
                if not pending:
                    if flags & 4:
                        installed.add(appid)
                    continue
                phase = "download" if dl < to_dl or to_st == 0 else "install"
                got, total = (dl, to_dl) if phase == "download" else (st, to_st)
                moved = (appid in prev and got != prev[appid][1]) \
                    or now - mtime(path) < FRESH \
                    or now - newest_in(lib + "/downloading/" + appid) < FRESH
                if not moved or total <= 0:
                    continue
                seen.add(appid)
                if appid in prev and now > prev[appid][0]:
                    inst = max(0.0, (got - prev[appid][1]) / (now - prev[appid][0]))
                    speed[appid] = inst if appid not in speed else speed[appid] * 0.7 + inst * 0.3
                prev[appid] = (now, got)
                sp = speed.get(appid, 0.0)
                items.append({"appid": appid, "name": name, "phase": phase, "got": got, "total": total,
                              "speed": int(sp), "eta": int((total - got) / sp) if sp > 1 else -1})
        started = [i["name"] for i in items if i["appid"] not in active]
        done = [active[a] for a in active if a not in seen and a in installed]
        for i in items:
            active[i["appid"]] = i["name"]
        for a in list(active):
            if a not in seen:
                del active[a]
                prev.pop(a, None)
                speed.pop(a, None)
        items.sort(key=lambda i: -i["speed"])
        try:
            sys.stdout.write(json.dumps({"items": items, "started": started, "done": done}) + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            return 0
        time.sleep(POLL)


if __name__ == "__main__":
    sys.exit(main())
