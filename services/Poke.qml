pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The Pokemon team. scripts/poke.py turns your GitHub contributions into levels and writes
// ~/.cache/glory/poke-state.json; this singleton reads it and re-syncs every 30 minutes.
Singleton {
    id: root

    readonly property string stateFile: Quickshell.env("HOME") + "/.cache/glory/poke-state.json"
    property var trainer: ({ login: "", total: 0, streak: 0, today: 0, score: 0, multiplier: 1 })
    property var team: []
    property int leader: 0
    readonly property var lead: team[leader] ?? null
    property bool syncing: false
    signal evolved(var names)

    FileView {
        id: file
        path: root.stateFile
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text())
                root.trainer = j.trainer
                root.team = j.team
                if (root.leader >= j.team.length) root.leader = 0
                if (j.evolved && j.evolved.length) root.evolved(j.evolved)
            } catch (e) {}
        }
    }

    Process {
        id: sync
        command: ["python3", "-I", Quickshell.shellPath("scripts/poke.py"), "sync"]
        onExited: root.syncing = false
    }
    function refresh() { if (!syncing) { syncing = true; sync.running = true } }
    Timer { interval: 30 * 60 * 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }

    // type colours (the games' palette, slightly softened for glass)
    readonly property var typeColor: ({
        normal: "#a8a77a", fire: "#ee8130", water: "#6390f0", electric: "#f7d02c", grass: "#7ac74c", ice: "#96d9d6",
        fighting: "#c22e28", poison: "#a33ea1", ground: "#e2bf65", flying: "#a98ff3", psychic: "#f95587", bug: "#a6b91a",
        rock: "#b6a136", ghost: "#735797", dragon: "#6f35fc", dark: "#705746", steel: "#b7b7ce", fairy: "#d685ad"
    })
    function cap(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : "" }
}
