#!/usr/bin/env python3
"""Claude Code PermissionRequest hook: ask in the GLORY pill instead of the terminal.

Shows the request in the pill (Allow / Deny, 30 s) when you are NOT looking at a
terminal. If a terminal is focused, the request is long/unclear, GLORY isn't
running, or nobody answers in time, it prints nothing and Claude Code shows its
normal prompt. Idea from Panacea's agent-approval.py (MIT); rewritten for GLORY.

    glory-approve.py claude     (reads the hook JSON on stdin)
"""
import json
import os
import subprocess
import sys
import time
import uuid
from pathlib import Path

WAIT = 30.0
TERMINALS = ("kitty", "foot", "alacritty", "wezterm", "ghostty", "konsole", "xterm", "terminal")
RUN = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "glory-approve"


def terminal_focused() -> bool:
    try:
        r = subprocess.run(["hyprctl", "-j", "activewindow"], capture_output=True, text=True, timeout=1, check=True)
        cls = str(json.loads(r.stdout or "{}").get("class", "")).lower()
        return any(t in cls for t in TERMINALS)
    except Exception:
        return True          # can't tell: don't steal the prompt


def describe(tool: str, inp: dict):
    """Return the exact text to show, or None to defer to the normal prompt."""
    if tool == "Bash":
        cmd = str(inp.get("command") or "")
        # only offer a decision when the whole command fits on the card
        if not cmd or len(cmd) > 220 or cmd.count("\n") > 3:
            return None
        return cmd
    if tool in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
        p = str(inp.get("file_path") or inp.get("notebook_path") or "")
        return (tool.lower() + "  " + p) if p else None
    if tool == "WebFetch":
        u = str(inp.get("url") or "")
        return ("fetch  " + u) if u and len(u) <= 220 else None
    return None


def qs(*args) -> bool:
    try:
        r = subprocess.run(["qs", "-c", "glory", "ipc", "call", "approve", *args],
                           capture_output=True, text=True, timeout=3)
        return r.returncode == 0
    except Exception:
        return False


def settings() -> dict:
    try:
        return json.loads((Path.home() / ".config/glory/settings.json").read_text())
    except Exception:
        return {}


def main() -> None:
    global WAIT
    agent = sys.argv[1] if len(sys.argv) > 1 else "claude"
    cfg = settings()
    if cfg.get("approvals") is False or os.environ.get("GLORY_ASK"):
        return   # off, or the pill's own Ask chat (its tools are pre-approved)
    WAIT = float(max(5, int(cfg.get("approvalSeconds", 30))))
    try:
        data = json.load(sys.stdin)
    except ValueError:
        return
    if not cfg.get("approveInTerminal", False) and terminal_focused():
        return
    tool = str(data.get("tool_name") or "")
    inp = data.get("tool_input") or {}
    text = describe(tool, inp if isinstance(inp, dict) else {})
    if text is None:
        return
    where = os.path.basename(str(data.get("cwd") or os.getcwd())) or "~"
    rid = uuid.uuid4().hex[:16]
    RUN.mkdir(parents=True, exist_ok=True)
    answer = RUN / rid
    if not qs("ask", rid, {"claude": "Claude Code"}.get(agent, agent), tool, text, where):
        return
    t0 = time.monotonic()
    while time.monotonic() - t0 < WAIT:
        if answer.exists():
            choice = answer.read_text().strip()
            answer.unlink(missing_ok=True)
            if choice in ("allow", "deny"):
                decision = {"behavior": choice}
                if choice == "deny":
                    decision["message"] = "Denied from the GLORY pill."
                print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": decision}}))
            return
        time.sleep(0.15)
    qs("cancel", rid)


if __name__ == "__main__":
    main()
