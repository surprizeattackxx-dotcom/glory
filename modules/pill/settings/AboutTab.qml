import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    property bool active: false

    property var deps: []
    function probe() {
        if (!probeProc.running) probeProc.running = true
    }
    onActiveChanged: if (active && !deps.length) probe()

    Process {
        id: probeProc
        command: [
            "sh", "-c",
            "check_bin() { command -v \"$1\" >/dev/null 2>&1 && echo 1 || echo 0; }; " +
            "check_x() { test -x \"$1\" && echo 1 || echo 0; }; " +
            "echo venv:$(check_x \"$HOME/.local/share/glory/venv/bin/python\"); " +
            "echo qalc:$(check_bin qalc); " +
            "echo claude:$(check_bin claude); " +
            "echo gh:$(check_bin gh); " +
            "echo nvidia:$(check_bin nvidia-smi); " +
            "echo ddcutil:$(check_bin ddcutil); " +
            "echo adb:$(if command -v adb >/dev/null 2>&1 || test -x \"$HOME/.local/opt/platform-tools-dl/platform-tools/adb\"; then echo 1; else echo 0; fi); " +
            "echo hyprsunset:$(check_bin hyprsunset); " +
            "echo easyeffects:$(check_bin easyeffects); " +
            "echo tesseract:$(check_bin tesseract)"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {}
                for (const line of text.trim().split("\n")) {
                    const p = line.split(":")
                    if (p.length === 2) map[p[0]] = p[1] === "1"
                }
                tab.deps = [
                    { name: "Python venv", role: "Outlines, audio wave, song recognition", ok: !!map.venv },
                    { name: "qalc", role: "Spotlight = math, units and currency", ok: !!map.qalc },
                    { name: "claude", role: "Spotlight @ chat and approvals", ok: !!map.claude },
                    { name: "gh", role: "GitHub streak and Pokémon team", ok: !!map.gh },
                    { name: "nvidia-smi", role: "GPU load, VRAM and temperature", ok: !!map.nvidia },
                    { name: "ddcutil", role: "Monitor DDC/CI brightness control", ok: !!map.ddcutil },
                    { name: "adb", role: "TV remote power, volume and HDMI", ok: !!map.adb },
                    { name: "hyprsunset", role: "Night light colour temperature", ok: !!map.hyprsunset },
                    { name: "easyeffects", role: "Audio tuner EQ presets", ok: !!map.easyeffects },
                    { name: "tesseract", role: "Screenshot OCR text extraction", ok: !!map.tesseract }
                ]
            }
        }
    }

    SettingGroup {
        title: "GLORY"
        SettingRow { label: "Config file"; hint: "~/.config/glory/settings.json"
            SettingBtn { label: "Open"; onClicked: Quickshell.execDetached(["xdg-open", Config.dir + "/settings.json"]) } }
        SettingRow { label: "Reload the shell"; hint: "qs -c glory"
            SettingBtn { label: "Reload"; onClicked: Quickshell.reload(false) } }
        SettingRow { label: "Reset everything"; hint: "Keeps a copy as settings.json.bak"
            SettingBtn { label: "Reset"; tint: Theme.error; onClicked: Config.resetAll() } }
    }

    SettingGroup {
        title: "Capabilities"
        SettingRow {
            label: "Optional integrations"
            hint: tab.deps.length ? tab.deps.filter(d => d.ok).length + " of " + tab.deps.length + " available" : "Checking…"
            SettingBtn { label: "Refresh"; onClicked: tab.probe() }
        }
        Repeater {
            model: tab.deps
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                hint: modelData.role
                Text {
                    text: modelData.ok ? "ready" : "missing"
                    color: modelData.ok ? Theme.ok : Theme.pillDim
                    font { family: Theme.fontMono; pixelSize: Theme.px(11); weight: Font.Medium }
                }
            }
        }
    }

    SettingGroup {
        title: "Ideas From"
        Text {
            width: parent.width; leftPadding: Theme.px(10); rightPadding: Theme.px(10); topPadding: Theme.px(6); bottomPadding: Theme.px(6)
            wrapMode: Text.WordWrap; color: Theme.pillDim; lineHeight: 1.3
            font { family: Theme.fontMono; pixelSize: Theme.px(10) }
            text: "ChillPill-Shell · impasto · eqsh · ArchEclipse · Panacea · end-4 · caelestia · pocket-dots · ii-lacuna"
        }
    }
}
