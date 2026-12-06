#!/usr/bin/env python3
"""GLORY as an MCP server (stdio), so Claude Code / Codex / OpenCode / Hermes can drive the desktop shell safely.

Every change goes through GLORY's accept-or-revert panel: it is applied, then undone after 10 s unless the user presses Enter.
Agents can only use the fixed action catalog (no shell, no arbitrary settings). No dependencies beyond the stdlib.

  claude mcp add glory -- python3 ~/Projects/glory/scripts/glory-mcp.py
"""
import json, subprocess, sys

def ipc(*a):
    r = subprocess.run(["qs", "-c", "glory", "ipc", "call", *a], capture_output=True, text=True, timeout=8)
    return (r.stdout or r.stderr).strip()

TOOLS = [
    {"name": "glory_state", "description": "Current desktop state: EQ preset/presets, night light, caffeine, volume, safe settings, saved scenes.",
     "inputSchema": {"type": "object", "properties": {}}},
    {"name": "glory_do", "description": "Change the desktop. Applies the actions immediately and shows the user a 10-second Keep/Revert panel; "
     "if they don't press Enter the change is undone, so say plainly what you did. Actions (field \"do\"): "
     "eq_load{preset}, eq_bypass{on}, nightlight{on}, night_temp{k 1500-6500}, caffeine{on}, volume{percent 0-150}, mute{on}, "
     "setting{key: osd|wavy|showWeather|eqAuto|dlIsland|shotIsland|notifIsland|nightAuto|rotateMin|osdMs, value}, "
     "open{panel: spotlight|settings|calendar|tuner|notes|shelf|screentime|clips|net|control}. Max 8 per call; unknown actions are refused.",
     "inputSchema": {"type": "object", "required": ["actions"], "properties": {
         "say": {"type": "string", "description": "One short sentence shown to the user as the title."},
         "actions": {"type": "array", "items": {"type": "object", "required": ["do"], "properties": {"do": {"type": "string"}}}}}}},
    {"name": "glory_scenes", "description": "List the user's saved scenes (named action sets).", "inputSchema": {"type": "object", "properties": {}}},
    {"name": "glory_run_scene", "description": "Run a saved scene by name (same Keep/Revert panel).",
     "inputSchema": {"type": "object", "required": ["name"], "properties": {"name": {"type": "string"}}}},
    {"name": "glory_confirm_state", "description": "Is a Keep/Revert panel still waiting for the user, and how many seconds are left.",
     "inputSchema": {"type": "object", "properties": {}}},
]

def call(name, a):
    if name == "glory_state":
        return json.dumps({"state": json.loads(ipc("agent", "state")), "scenes": json.loads(ipc("agent", "scenes"))})
    if name == "glory_do":
        acts = a.get("actions")
        if not isinstance(acts, list) or not acts:
            return "actions must be a non-empty list"
        out = ipc("agent", "plan", json.dumps({"say": str(a.get("say") or "An agent wants to change a few things"), "actions": acts[:8]}))
        return out + "  (the user has 10 s to press Enter to keep it; otherwise it is reverted)"
    if name == "glory_scenes":
        return ipc("agent", "scenes")
    if name == "glory_run_scene":
        return "started" if ipc("agent", "scene", str(a.get("name", ""))) == "true" else "no such scene"
    if name == "glory_confirm_state":
        return ipc("confirm", "state")
    raise KeyError(name)

def send(o): sys.stdout.write(json.dumps(o) + "\n"); sys.stdout.flush()

for line in sys.stdin:
    try: m = json.loads(line)
    except ValueError: continue
    i, meth = m.get("id"), m.get("method", "")
    if i is None: continue                                   # notifications need no reply
    if meth == "initialize":
        send({"jsonrpc": "2.0", "id": i, "result": {"protocolVersion": m.get("params", {}).get("protocolVersion", "2025-06-18"),
              "capabilities": {"tools": {}}, "serverInfo": {"name": "glory", "version": "1.0"}}})
    elif meth == "tools/list":
        send({"jsonrpc": "2.0", "id": i, "result": {"tools": TOOLS}})
    elif meth == "tools/call":
        p = m.get("params", {})
        try:
            send({"jsonrpc": "2.0", "id": i, "result": {"content": [{"type": "text", "text": call(p.get("name"), p.get("arguments") or {})}]}})
        except Exception as e:
            send({"jsonrpc": "2.0", "id": i, "result": {"isError": True, "content": [{"type": "text", "text": "GLORY not reachable: %s" % e}]}})
    elif meth == "ping":
        send({"jsonrpc": "2.0", "id": i, "result": {}})
    else:
        send({"jsonrpc": "2.0", "id": i, "error": {"code": -32601, "message": "unknown method"}})
