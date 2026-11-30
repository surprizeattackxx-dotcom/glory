pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import qs.core

// Little "something happened" splashes for the pill: a Bluetooth device connects
// (with its battery), the output device changes, Do-not-disturb flips.
// Idea: eqsh notch instances / Tide-island BluetoothConnectionTracker; reimplemented.
Singleton {
    id: root
    property bool ready: false
    Timer { running: true; interval: 4000; onTriggered: root.ready = true }

    function devGlyph(icon) {
        const i = (icon ?? "").toLowerCase()
        return i.includes("gaming") || i.includes("joystick") || i.includes("input-gaming") ? "\uf11b"
             : i.includes("headset") || i.includes("headphone") || i.includes("audio") ? "\uf025"
             : i.includes("phone") ? "\uf10b"
             : i.includes("mouse") ? "\uf245"
             : i.includes("keyboard") ? "\uf11c"
             : "\uf293"
    }

    Instantiator {
        model: Bluetooth.devices
        delegate: QtObject {
            required property var modelData
            property bool was: modelData.connected
            readonly property bool now: modelData.connected
            onNowChanged: {
                if (root.ready && now !== was) {
                    const bat = modelData.batteryAvailable ? "  ·  " + Math.round(modelData.battery * 100) + "%" : ""
                    Island.splash(root.devGlyph(modelData.icon), modelData.name || modelData.deviceName,
                                  (now ? "connected" : "disconnected") + bat, now ? "ok" : "dim",
                                  modelData.batteryAvailable && now ? modelData.battery : -1)
                }
                was = now
            }
        }
    }

    readonly property var sink: Pipewire.defaultAudioSink
    onSinkChanged: if (ready && sink) Island.splash("\uf028", sink.description || sink.nickname || sink.name, "is your output now", "ok", -1)

    Connections {
        target: Desk
        function onDndChanged() { if (root.ready) Island.splash(Desk.dnd ? "\uf1f6" : "\uf0f3", Desk.dnd ? "Silent" : "Notifications on", Desk.dnd ? "notifications held" : "", Desk.dnd ? "dim" : "ok", -1) }
    }
}
