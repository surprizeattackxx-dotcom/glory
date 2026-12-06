#!/usr/bin/env python3
"""Facts about one crash, for a human or an AI to read. Sends/stores nothing itself.

    crash-brief.py <pid> <timestamp-usec>

Uses `coredumpctl info` (it already carries the symbolized stack trace of the crashing thread), checks the boring causes first
(out of memory), and lists what else was crashing around then. It never reads the core file, which can hold passwords and tokens.
Command-line arguments are scrubbed of anything that looks like a secret.
"""
import re, subprocess, sys

def run(*a, t=20):
    try:
        return subprocess.run(a, capture_output=True, text=True, timeout=t).stdout
    except Exception as e:
        return "(failed: %s)" % e

SECRET = re.compile(r"((?:token|secret|password|passwd|pass|key|auth|bearer|session)[A-Za-z_-]*[=: ]+)\S+", re.I)
LONG = re.compile(r"\b[A-Za-z0-9+/_-]{32,}={0,2}\b")
def scrub(s):
    out = []
    for line in s.splitlines():
        if re.match(r"\s*(Command Line|Message):", line) or "--" in line:
            line = LONG.sub("<redacted>", SECRET.sub(r"\1<redacted>", line))       # args can carry tokens; the stack trace must stay readable
        out.append(line)
    return "\n".join(out)

pid = sys.argv[1] if len(sys.argv) > 1 else ""
if not pid.isdigit():
    sys.exit("usage: crash-brief.py <pid> [timestamp-usec]")
info = run("coredumpctl", "info", pid, "--no-pager")
keep = []
for line in info.splitlines():
    if line.strip().startswith(("Storage:", "Machine ID:", "Boot ID:", "Hostname:", "Owner UID:", "UID:", "GID:")):
        continue
    keep.append(line)
print("== coredumpctl info (core file NOT read) ==")
print(scrub("\n".join(keep)[:6000]))

ts = sys.argv[2] if len(sys.argv) > 2 and sys.argv[2].isdigit() else ""
if ts:
    sec = int(ts) // 1_000_000
    when = "@%d" % sec
    print("\n== kernel/OOM lines within 10 s of the crash ==")
    k = run("journalctl", "-k", "--no-pager", "-q", "--since", "@%d" % (sec - 10), "--until", "@%d" % (sec + 10))
    hits = [l for l in k.splitlines() if re.search(r"oom|out of memory|segfault|trap|killed process", l, re.I)]
    print("\n".join(hits[:12]) or "none")
    print("\n== other crashes in the 5 minutes around it ==")
    j = run("coredumpctl", "list", "--no-pager", "-q", "--since", "@%d" % (sec - 300), "--until", "@%d" % (sec + 300))
    print(j.strip()[:1500] or "none")
print("\n== memory now ==")
print(run("free", "-h").strip())
