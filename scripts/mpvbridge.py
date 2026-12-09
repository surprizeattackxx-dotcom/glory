#!/usr/bin/env python3
"""Report what Conduit's mpv is playing, for GLORY's media player.

mpv has no MPRIS, but Conduit starts it with --input-ipc-server=/tmp/conduit-mpv-*.sock. This watches those sockets and prints one JSON
line to stdout whenever the picked player's state changes (title, paused, time, duration, art). Commands come in on stdin as one JSON
line each: {"cmd": "toggle" | "seek" | "stop", "value": <seconds>}.  Read-only otherwise: it never starts or alters playback by itself.
Pass --once to print one state and exit (used for testing).
"""
import glob, json, os, socket, sys, threading, time

PATTERNS = ["/tmp/conduit-mpv-*.sock", os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/run/user/%d" % os.getuid()), "mpv*.sock")]


def ask(path, *command, timeout=0.6):
    """One mpv IPC request. Returns the 'data' field, or raises."""
    s = socket.socket(socket.AF_UNIX)
    s.settimeout(timeout)
    try:
        s.connect(path)
        s.sendall((json.dumps({"command": list(command), "request_id": 7}) + "\n").encode())
        buf = b""
        end = time.time() + timeout
        while time.time() < end:
            buf += s.recv(65536)
            for line in buf.split(b"\n"):
                try:
                    m = json.loads(line)
                except ValueError:
                    continue
                if m.get("request_id") == 7:
                    if m.get("error") != "success":
                        raise KeyError(m.get("error"))
                    return m.get("data")
        raise TimeoutError(path)
    finally:
        s.close()


def prop(path, name, default=None):
    try:
        return ask(path, "get_property", name)
    except (OSError, KeyError, TimeoutError):
        return default


def state_of(path):
    title = prop(path, "force-media-title") or prop(path, "media-title") or ""
    opts = prop(path, "options/script-opts", {}) or {}
    art = opts.get("conduit-art", "") if isinstance(opts, dict) else ""
    return {
        "sock": path,
        "title": title,
        "paused": bool(prop(path, "pause", False)),
        "idle": bool(prop(path, "idle-active", False)),
        "pos": prop(path, "time-pos", 0) or 0,
        "dur": prop(path, "duration", 0) or 0,
        "art": ("file://" + art) if art and os.path.exists(art) else "",
    }


def sockets():
    found = []
    for pat in PATTERNS:
        found += glob.glob(pat)
    return sorted(found, key=lambda p: os.path.getmtime(p), reverse=True)


def pick():
    """Newest socket that answers and is not idle."""
    for p in sockets():
        try:
            st = state_of(p)
        except Exception:
            continue
        if not st["idle"] and st["title"]:
            return st
    return None


current = {"sock": None}


def commands():
    for line in sys.stdin:
        try:
            c = json.loads(line)
        except ValueError:
            continue
        sock = current["sock"]
        if not sock:
            continue
        try:
            if c.get("cmd") == "toggle":
                ask(sock, "cycle", "pause")
            elif c.get("cmd") == "seek":
                ask(sock, "seek", float(c.get("value", 0)), "absolute")
            elif c.get("cmd") == "stop":
                ask(sock, "quit")
        except Exception:
            pass


def main():
    if "--once" in sys.argv:
        print(json.dumps(pick() or {"none": True}))
        return
    threading.Thread(target=commands, daemon=True).start()
    last = None
    while True:
        st = pick()
        current["sock"] = st["sock"] if st else None
        out = json.dumps(st or {"none": True}, sort_keys=True)
        if out != last:
            print(out, flush=True)
            last = out
        time.sleep(0.5 if st and not st["paused"] else 1.5)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
