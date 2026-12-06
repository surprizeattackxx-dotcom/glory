---
name: glory-desktop
description: Use when asked to change the user's desktop (night light, volume, EQ preset, caffeine, open a panel) on this GLORY/Hyprland machine. Changes go through GLORY's Keep/Revert panel.
---
Prefer the MCP tools (`glory_state`, `glory_do`, `glory_scenes`, `glory_run_scene`) from `scripts/glory-mcp.py`; without MCP use
`qs -c glory ipc call agent state|plan '<json>'|scene <name>`.

- Read `glory_state` first. Never invent EQ preset names; use `state.eq.presets`.
- `glory_do` applies at once and the user has 10 s to press Enter to keep it, otherwise it reverts. Say what you changed.
- Only catalog actions are accepted; anything else is refused. There is no shell access through GLORY.
- Don't test against a running game or music player, and don't restart GLORY while a game is focused.
