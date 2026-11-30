#!/usr/bin/env python3
"""Tiny spectrum for the pill: captures what the default output plays (PipeWire
monitor via pw-record) and prints BARS values 0-9 per line, ~30 times a second.
Run only while something plays; quits when its stdout closes.

    wave.py [BARS]
"""
import os
import subprocess
import sys

import numpy as np

BARS = int(sys.argv[1]) if len(sys.argv) > 1 else 12
RATE = 44100
HOP = RATE // 30                 # one line every ~33 ms
N = 2048                         # FFT window
# log-spaced bands, 50 Hz .. 12 kHz
edges = np.geomspace(50, 12000, BARS + 1)
freqs = np.fft.rfftfreq(N, 1 / RATE)
bands = [(np.searchsorted(freqs, lo), max(np.searchsorted(freqs, hi), np.searchsorted(freqs, lo) + 1))
         for lo, hi in zip(edges[:-1], edges[1:])]
window = np.hanning(N).astype(np.float32)

rec = subprocess.Popen(["pw-record", "-P", "stream.capture.sink=true", "-P", "node.name=glory-wave",
                        "--format", "s16", "--channels", "1", "--rate", str(RATE), "-"],
                       stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
buf = np.zeros(N, np.float32)
peak = 1e-3
smooth = np.zeros(BARS)
try:
    while True:
        raw = rec.stdout.read(HOP * 2)
        if not raw:
            break
        x = np.frombuffer(raw, np.int16).astype(np.float32) / 32768.0
        buf = np.roll(buf, -len(x)); buf[-len(x):] = x
        mag = np.abs(np.fft.rfft(buf * window))
        v = np.array([mag[a:b].mean() for a, b in bands]) * np.linspace(1.0, 3.0, BARS)  # lift the highs
        peak = max(peak * 0.995, v.max(), 1e-3)                                            # slow auto-gain
        v = np.clip(v / peak, 0, 1)
        smooth = np.where(v > smooth, v, smooth * 0.82 + v * 0.18)                        # fast attack, slow fall
        sys.stdout.write("".join(str(int(round(s * 9))) for s in smooth) + "\n")
        sys.stdout.flush()
except (BrokenPipeError, KeyboardInterrupt):
    pass
finally:
    rec.terminate()
    try:
        sys.stdout.close()
    except Exception:
        os._exit(0)
