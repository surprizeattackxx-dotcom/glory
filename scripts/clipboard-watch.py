#!/usr/bin/env python3
"""Stream clipboard changes as one JSON object per line.

`wl-paste --watch` runs its command once per clipboard change, but the payload
can be several lines, so there is no reliable delimiter. Running the payload
through base64 first makes every event exactly one line; this wrapper decodes it
and prints {"value": "..."} per change, skipping repeats.

Used by services/Clipboard.qml. Standard library only.
"""
import base64
import json
import subprocess
import sys

# Only text: with an image on the clipboard `wl-paste` would otherwise return the
# raw PNG bytes. base64 -w0 keeps the whole clipboard on one line, so readline()
# is one event, and the trailing echo terminates it.
WATCH = ["wl-paste", "--watch", "sh", "-c", "wl-paste --type text --no-newline 2>/dev/null | base64 -w0; echo"]
MAX_BYTES = 64 * 1024


def main() -> int:
    try:
        proc = subprocess.Popen(WATCH, stdout=subprocess.PIPE, text=True)
    except FileNotFoundError:
        print("clipboard-watch: wl-paste not found", file=sys.stderr)
        return 1

    last = None
    for line in proc.stdout:
        line = line.strip()
        if not line:
            continue
        try:
            raw = base64.b64decode(line, validate=True)
            if len(raw) > MAX_BYTES:
                continue
            text = raw.decode("utf-8")
        except Exception:
            continue
        if not text.strip() or "\x00" in text or text == last:
            continue
        last = text
        sys.stdout.write(json.dumps({"value": text}) + "\n")
        sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main())
