#!/usr/bin/env python3
"""Spectrum for the audio tuner: BARS log-spaced bands 20 Hz .. 20 kHz of what an output plays.

    spectrum.py BARS [SINK_NAME]

Captures that sink's monitor (the default output when no name is given) and prints one line per
frame (~30 per second): BARS two-digit hex values 00..ff. Absolute scale (not auto-gained), with a
gentle tilt so a flat-ish mix doesn't look bass-only. Quits when its stdout closes.
"""
import os
import subprocess
import sys

import numpy as np

BARS = int(sys.argv[1]) if len(sys.argv) > 1 else 56
TARGET = sys.argv[2] if len(sys.argv) > 2 else ""
RATE = 48000
HOP = RATE // 30
N = 4096
edges = np.geomspace(20, 20000, BARS + 1)
centers = np.sqrt(edges[:-1] * edges[1:])
freqs = np.fft.rfftfreq(N, 1 / RATE)
lo = np.searchsorted(freqs, edges[:-1])
hi = np.maximum(np.searchsorted(freqs, edges[1:]), lo + 1)
tilt = 3.0 * np.log2(centers / 300.0)          # pink-ish: pull the highs up a little
window = np.hanning(N).astype(np.float32)

cmd = ["pw-record", "-P", "stream.capture.sink=true", "-P", "node.name=glory-eq-spectrum",
       "--format", "s16", "--channels", "1", "--rate", str(RATE)]
if TARGET:
    cmd += ["--target", TARGET]
rec = subprocess.Popen(cmd + ["-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
buf = np.zeros(N, np.float32)
smooth = np.zeros(BARS)
try:
    while True:
        raw = rec.stdout.read(HOP * 2)
        if not raw:
            break
        x = np.frombuffer(raw, np.int16).astype(np.float32) / 32768.0
        buf = np.roll(buf, -len(x))
        buf[-len(x):] = x
        mag = np.abs(np.fft.rfft(buf * window)) / (N / 4)             # a full-scale sine reads 1.0
        v = np.array([mag[a:b].max() for a, b in zip(lo, hi)])
        db = 20 * np.log10(v + 1e-7) + tilt
        v = np.clip((db + 78) / 66, 0, 1)
        smooth = np.where(v > smooth, v, smooth * 0.84 + v * 0.16)    # fast attack, slow fall
        sys.stdout.write("".join("%02x" % int(s * 255) for s in smooth) + "\n")
        sys.stdout.flush()
except (BrokenPipeError, KeyboardInterrupt):
    pass
finally:
    rec.terminate()
    try:
        sys.stdout.close()
    except Exception:
        os._exit(0)
