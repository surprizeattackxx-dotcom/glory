#!/usr/bin/env python3
"""What's playing? Records ~7 s of what your speakers play (PipeWire sink capture)
and asks Shazam (shazamio). Prints one JSON line:
  {"ok": true, "title": ..., "artist": ..., "art": ..., "url": ...}   or   {"ok": false, "error": ...}

    recognize.py [seconds]
"""
import asyncio
import json
import os
import subprocess
import sys
import tempfile

SECONDS = float(sys.argv[1]) if len(sys.argv) > 1 else 7.0


def out(**kw):
    print(json.dumps(kw), flush=True)


def record(path: str) -> bool:
    try:
        p = subprocess.Popen(["pw-record", "-P", "stream.capture.sink=true", "-P", "node.name=glory-wave-recognize",
                              "--format", "s16", "--channels", "2", "--rate", "44100", path],
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            p.wait(timeout=SECONDS)
        except subprocess.TimeoutExpired:
            p.terminate()
            p.wait(timeout=3)
        return os.path.exists(path) and os.path.getsize(path) > 44100
    except Exception:
        return False


async def ask(path: str):
    from shazamio import Shazam
    return await Shazam().recognize(path)


def main():
    with tempfile.TemporaryDirectory(prefix="glory-rec-") as d:
        wav = os.path.join(d, "clip.wav")
        if not record(wav):
            out(ok=False, error="couldn't record the speakers")
            return
        try:
            r = asyncio.run(ask(wav))
        except Exception as e:  # network etc.
            out(ok=False, error=str(e)[:120])
            return
    t = (r or {}).get("track")
    if not t:
        out(ok=False, error="no match")
        return
    imgs = t.get("images") or {}
    out(ok=True, title=t.get("title", ""), artist=t.get("subtitle", ""),
        art=imgs.get("coverart") or imgs.get("coverarthq") or "", url=t.get("url", ""))


if __name__ == "__main__":
    main()
