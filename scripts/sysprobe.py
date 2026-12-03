#!/usr/bin/env python3
"""JSON system probes for GLORY QML services (phone, syshealth)."""
from __future__ import annotations

import json
import shutil
import subprocess
import sys


def _run(cmd: list[str], timeout: float = 8.0) -> tuple[int, str]:
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return r.returncode, r.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return 1, ""


def probe_phone() -> dict:
    rc, devs = _run(["qdbus6", "org.kde.kdeconnect", "/modules/kdeconnect", "org.kde.kdeconnect.daemon.devices", "false", "true"])
    if rc != 0 or not devs:
        return {"id": "", "name": "", "reachable": False, "battery": -1, "charging": False}
    did = devs.splitlines()[0].strip()
    base = f"/modules/kdeconnect/devices/{did}"
    _, reach_s = _run(["qdbus6", "org.kde.kdeconnect", base, "org.kde.kdeconnect.device.isReachable"])
    _, name = _run(["qdbus6", "org.kde.kdeconnect", base, "org.kde.kdeconnect.device.name"])
    reachable = reach_s.lower() == "true"
    bat, chg = -1, False
    if reachable:
        rc_b, bat_s = _run(["qdbus6", "org.kde.kdeconnect", f"{base}/battery", "org.kde.kdeconnect.device.battery.charge"])
        _, chg_s = _run(["qdbus6", "org.kde.kdeconnect", f"{base}/battery", "org.kde.kdeconnect.device.battery.isCharging"])
        if rc_b == 0 and bat_s.lstrip("-").isdigit():
            bat = int(bat_s)
        chg = chg_s.lower() == "true"
    return {"id": did, "name": name, "reachable": reachable, "battery": bat, "charging": chg}


def probe_health() -> dict:
    pac_cmd = ["checkupdates"] if shutil.which("checkupdates") else ["pacman", "-Qu"]
    _, pac_out = _run(pac_cmd, timeout=20.0)
    pac = len([l for l in pac_out.splitlines() if l.strip()]) if pac_out else 0

    fp = 0
    if shutil.which("flatpak"):
        _, fp_out = _run(["flatpak", "remote-ls", "--updates", "--columns=application"], timeout=20.0)
        fp = len([l for l in fp_out.splitlines() if l.strip()]) if fp_out else 0

    _, fail_out = _run(["systemctl", "--user", "--failed", "--no-legend", "--plain"], timeout=5.0)
    failed_lines = [l.split()[0] for l in fail_out.splitlines() if l.strip()]
    return {
        "pacman": pac,
        "flatpak": fp,
        "failed": len(failed_lines),
        "failedNames": ",".join(failed_lines),
    }


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    mode = args[0] if args else ""
    if mode == "phone":
        print(json.dumps(probe_phone()))
        return 0
    if mode == "health":
        print(json.dumps(probe_health()))
        return 0
    print(json.dumps({"error": "usage: sysprobe.py <phone|health>"}), file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
