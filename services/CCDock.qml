pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// The icon buttons at the bottom of the control center: a catalog of everything a button can do, and the user's chosen list (Config ccDock).
// run(id, close) gets the panel's own close function so a button can dismiss the panel first when it opens something full-screen.
Singleton {
    id: root
    readonly property var defaults: ["wallpaper", "overview", "notes", "shelf", "clips", "ask", "shazam", "displays"]
    readonly property var catalog: [
        { id: "wallpaper", g: "\uf03e", l: "Wallpaper" },
        { id: "overview", g: "\uf00a", l: "Overview" },
        { id: "notes", g: "\uf249", l: "Notes" },
        { id: "shelf", g: "\uf187", l: "Shelf" },
        { id: "clips", g: "\uf0ea", l: "Clipboard" },
        { id: "ask", g: "\uf27a", l: "Ask" },
        { id: "shazam", g: "\uf001", l: "Shazam" },
        { id: "displays", g: "\uf108", l: "Displays" },
        { id: "calendar", g: "\uf133", l: "Calendar" },
        { id: "screentime", g: "\uf017", l: "Screen time" },
        { id: "net", g: "\uf1eb", l: "Network" },
        { id: "tuner", g: "\uf1de", l: "Equalizer" },
        { id: "tv", g: "\uf26c", l: "TV remote" },
        { id: "record", g: "\uf03d", l: "Record screen" },
        { id: "brief", g: "\uf0f3", l: "Day brief" },
        { id: "settings", g: "\uf013", l: "Settings" },
        { id: "lock", g: "\uf023", l: "Lock" },
        { id: "power", g: "\uf011", l: "Power" }
    ]
    function find(id) { return catalog.find(c => c.id === id) ?? null }
    readonly property var chosen: {
        const want = Config.s.ccDock && Config.s.ccDock.length ? Config.s.ccDock : defaults
        return want.map(find).filter(x => x)
    }
    readonly property var available: catalog.filter(c => (Config.s.ccDock && Config.s.ccDock.length ? Config.s.ccDock : defaults).indexOf(c.id) < 0)

    function cur() { return (Config.s.ccDock && Config.s.ccDock.length ? Config.s.ccDock : defaults).slice() }
    function add(id) { const l = cur(); if (l.length < 16 && l.indexOf(id) < 0) { l.push(id); Config.s.ccDock = l } }
    function remove(id) { const l = cur().filter(x => x !== id); Config.s.ccDock = l.length ? l : ["settings"] }
    function move(id, d) {
        const l = cur(), i = l.indexOf(id), j = i + d
        if (i < 0 || j < 0 || j >= l.length) return
        l.splice(i, 1); l.splice(j, 0, id); Config.s.ccDock = l
    }
    function reset() { Config.s.ccDock = [] }

    function run(id, close) {
        switch (id) {
        case "wallpaper": close(); Desk.pickerOpen = true; break
        case "overview": close(); Desk.overviewOpen = true; break
        case "shazam": close(); Recognize.start(); break
        case "record": close(); Rec.toggle("region"); break
        case "brief": close(); Brief.now(); break
        case "lock": close(); Lock.lock(); break
        case "power": close(); Desk.sessionOpen = true; break
        case "displays": Desk.pillState = "monitors"; break
        case "settings": Desk.pillState = "settings"; break
        case "clips": Desk.pillState = "clips"; break
        default: Desk.pillState = id            // notes, shelf, ask, calendar, screentime, net, tuner, tv
        }
    }

    IpcHandler {
        target: "ccdock"
        function list(): string { return JSON.stringify(root.chosen.map(c => c.id)) }
        function add(id: string): void { root.add(id) }
        function remove(id: string): void { root.remove(id) }
        function move(id: string, d: int): void { root.move(id, d) }
        function reset(): void { root.reset() }
        function run(id: string): void { root.run(id, () => { Desk.pillState = "" }) }
    }
}
