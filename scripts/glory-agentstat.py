#!/usr/bin/env python3
"""Claude Code hook (UserPromptSubmit / Notification / Stop / SessionEnd): report agent state to the GLORY pill.
Never blocks and never prints; if GLORY isn't running it does nothing. Runs of GLORY's own Ask (GLORY_ASK=1) are skipped."""
import json, os, subprocess, sys

if os.environ.get("GLORY_ASK"):
    sys.exit(0)
agent = sys.argv[1] if len(sys.argv) > 1 else "claude"
try:
    d = json.load(sys.stdin)
except ValueError:
    sys.exit(0)
ev = d.get("hook_event_name", "")
sid = str(d.get("session_id") or "x")[:12]
proj = os.path.basename(str(d.get("cwd") or "")) or ""
if ev == "UserPromptSubmit":
    state, text = "working", proj + ": " + " ".join(str(d.get("prompt") or "").split())[:50]
elif ev == "Notification":
    state, text = "waiting", " ".join(str(d.get("message") or "needs you").split())[:70]
elif ev == "Stop":
    state, text = "done", proj
elif ev == "SessionEnd":
    state, text = "gone", ""
else:
    sys.exit(0)
try:
    subprocess.run(["qs", "-c", "glory", "ipc", "call", "agents", "set", agent + "-" + sid, agent, state, text],
                   capture_output=True, timeout=3)
except Exception:
    pass
