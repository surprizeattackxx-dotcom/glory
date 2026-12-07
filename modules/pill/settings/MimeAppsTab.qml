import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.components

Column {
    id: tab
    width: parent ? parent.width : 0
    spacing: Theme.px(4)
    signal escaped()

    property bool loaded: false
    property bool busy: false
    property string filePath: ""
    property string statusMsg: ""
    property var quickList: []
    property var defaultList: []
    property var allApps: []

    property string filterText: ""
    property bool showAllRows: false
    property string expandedKey: ""    // "q:<groupId>" or "m:<mime>"
    property bool pickerShowAll: false
    property string pickerQuery: ""

    property string newMime: ""
    property string newApp: ""

    readonly property var filteredDefaults: {
        const q = filterText.trim().toLowerCase()
        if (!q) return defaultList
        return defaultList.filter(r =>
            r.mime.toLowerCase().includes(q)
            || r.appName.toLowerCase().includes(q)
            || r.desktop.toLowerCase().includes(q)
        )
    }
    readonly property var visibleDefaults: showAllRows || filterText.trim() !== ""
        ? filteredDefaults.slice(0, 250)
        : filteredDefaults.slice(0, 30)

    function runCmd(args, msg) {
        if (mimeP.running) return
        busy = true
        if (msg) statusMsg = msg
        mimeP.command = ["python3", Quickshell.shellPath("scripts/mimeapps.py")].concat(args)
        mimeP.running = true
    }

    function reload() { runCmd(["list"], "") }
    function setGroup(gid, desktop) {
        expandedKey = ""
        pickerShowAll = false
        pickerQuery = ""
        runCmd(["set-group", gid, desktop], "Saved")
    }
    function setMime(mime, desktop) {
        expandedKey = ""
        pickerShowAll = false
        pickerQuery = ""
        runCmd(["set", mime, desktop], "Saved")
    }
    function removeMime(mime) {
        if (expandedKey === "m:" + mime) expandedKey = ""
        runCmd(["remove", mime], "Removed")
    }
    function toggleExpand(key) {
        if (expandedKey === key) {
            expandedKey = ""
        } else {
            expandedKey = key
            pickerShowAll = false
            pickerQuery = ""
        }
    }

    onVisibleChanged: if (visible && !loaded) reload()

    Timer { id: statusClear; interval: 2200; onTriggered: tab.statusMsg = "" }

    Process {
        id: mimeP
        stdout: StdioCollector {
            onStreamFinished: {
                tab.busy = false
                try {
                    const d = JSON.parse(text)
                    tab.filePath = d.path || ""
                    tab.quickList = d.quick || []
                    tab.defaultList = d.defaults || []
                    tab.allApps = d.apps || []
                    tab.loaded = true
                    if (tab.statusMsg) statusClear.restart()
                } catch (e) {
                    tab.statusMsg = "Parse error"
                }
            }
        }
        onExited: tab.busy = false
    }

    // ---- Quick Defaults ---------------------------------------------------
    SettingGroup {
        title: "Quick Defaults"

        SettingRow {
            label: "mimeapps.list"
            hint: tab.statusMsg ? tab.statusMsg : (tab.filePath || "~/.config/mimeapps.list") + "  ·  " + tab.defaultList.length + " rules"
            Row {
                spacing: Theme.px(6)
                SettingBtn { label: tab.busy ? "…" : "Reload"; onClicked: tab.reload() }
                SettingBtn {
                    label: "Open file"
                    onClicked: if (tab.filePath) Quickshell.execDetached(["xdg-open", tab.filePath])
                }
            }
        }

        Repeater {
            model: tab.quickList
            delegate: Column {
                id: qRow
                required property var modelData
                readonly property string ek: "q:" + modelData.id
                readonly property bool open: tab.expandedKey === ek
                width: parent ? parent.width : 0
                spacing: Theme.px(4)

                SettingRow {
                    label: qRow.modelData.label
                    hint: qRow.modelData.mimes.join(", ")
                    SettingBtn {
                        label: qRow.modelData.appName + (qRow.open ? "  ▴" : "  ▾")
                        onClicked: tab.toggleExpand(qRow.ek)
                    }
                }

                // Inline app picker
                Rectangle {
                    visible: qRow.open
                    width: parent.width
                    height: qPickCol.implicitHeight + Theme.px(16)
                    radius: Theme.px(10)
                    color: Theme.pitchCard
                    border.width: 1; border.color: Theme.hairline

                    Column {
                        id: qPickCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(8) }
                        spacing: Theme.px(6)

                        Flow {
                            width: parent.width; spacing: Theme.px(6)
                            Repeater {
                                model: {
                                    if (!tab.pickerShowAll) return qRow.modelData.candidates || []
                                    const q = tab.pickerQuery.trim().toLowerCase()
                                    const list = q ? tab.allApps.filter(a => a.name.toLowerCase().includes(q) || a.id.toLowerCase().includes(q)) : tab.allApps
                                    return list.slice(0, 36)
                                }
                                delegate: Rectangle {
                                    id: chip
                                    required property var modelData
                                    readonly property bool cur: qRow.modelData.desktop === modelData.id
                                    width: chipLbl.implicitWidth + Theme.px(16)
                                    height: Theme.px(26); radius: Theme.px(7)
                                    color: cur ? Theme.primary : chipMa.containsMouse ? Theme.pillHi : Theme.pill
                                    border.width: 1; border.color: cur ? Theme.primary : Theme.hairline
                                    Text {
                                        id: chipLbl; anchors.centerIn: parent
                                        text: chip.modelData.name
                                        color: cur ? Theme.inkOnPrimary : Theme.pillText
                                        font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: cur ? Font.Bold : Font.Normal }
                                    }
                                    MouseArea {
                                        id: chipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: tab.setGroup(qRow.modelData.id, chip.modelData.id)
                                    }
                                }
                            }
                        }

                        Row {
                            spacing: Theme.px(8)
                            SettingField {
                                visible: tab.pickerShowAll
                                width: Theme.px(210); height: Theme.px(26)
                                text: tab.pickerQuery
                                placeholder: "filter all installed apps…"
                                onTextChanged: tab.pickerQuery = text
                                onEscaped: tab.expandedKey = ""
                            }
                            SettingBtn {
                                label: tab.pickerShowAll ? "Compatible only" : "All apps (" + tab.allApps.length + ")"
                                onClicked: { tab.pickerShowAll = !tab.pickerShowAll; tab.pickerQuery = "" }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Add a rule -------------------------------------------------------
    SettingGroup {
        title: "Add Rule"
        Row {
            width: parent.width; spacing: Theme.px(6)
            SettingField {
                id: addMimeF
                width: (parent.width - Theme.px(64)) * 0.5
                text: tab.newMime
                placeholder: "mime/type (e.g. text/markdown)"
                onTextChanged: tab.newMime = text
                onEscaped: tab.escaped()
            }
            SettingField {
                id: addAppF
                width: (parent.width - Theme.px(64)) * 0.5
                text: tab.newApp
                placeholder: "app.desktop (e.g. org.kde.kate.desktop)"
                onTextChanged: tab.newApp = text
                onAccepted: if (tab.newMime.trim() && tab.newApp.trim()) {
                    tab.setMime(tab.newMime.trim(), tab.newApp.trim())
                    tab.newMime = ""; tab.newApp = ""
                }
                onEscaped: tab.escaped()
            }
            SettingBtn {
                label: "Add"
                onClicked: {
                    if (!tab.newMime.trim() || !tab.newApp.trim()) return
                    tab.setMime(tab.newMime.trim(), tab.newApp.trim())
                    tab.newMime = ""; tab.newApp = ""
                }
            }
        }
        // Quick autocomplete chips when typing in the app field
        Flow {
            visible: tab.newApp.trim().length > 0
            width: parent.width; spacing: Theme.px(5)
            Repeater {
                model: {
                    const q = tab.newApp.trim().toLowerCase()
                    if (!q) return []
                    return tab.allApps.filter(a => a.name.toLowerCase().includes(q) || a.id.toLowerCase().includes(q)).slice(0, 8)
                }
                delegate: Rectangle {
                    id: acChip
                    required property var modelData
                    width: acLbl.implicitWidth + Theme.px(14); height: Theme.px(24); radius: Theme.px(6)
                    color: acMa.containsMouse ? Theme.pillHi : Theme.pill
                    border.width: 1; border.color: Theme.hairline
                    Text {
                        id: acLbl; anchors.centerIn: parent
                        text: acChip.modelData.name + " (" + acChip.modelData.id + ")"
                        color: Theme.pillText
                        font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                    }
                    MouseArea {
                        id: acMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: tab.newApp = acChip.modelData.id
                    }
                }
            }
        }
    }

    // ---- All [Default Applications] ---------------------------------------
    SettingGroup {
        title: "Default Applications (" + tab.filteredDefaults.length + ")"

        Row {
            width: parent.width; spacing: Theme.px(6)
            SettingField {
                width: parent.width - (tab.filterText ? Theme.px(64) : 0)
                text: tab.filterText
                placeholder: "filter by mime type or app name…"
                onTextChanged: tab.filterText = text
                onEscaped: { tab.filterText = ""; tab.escaped() }
            }
            SettingBtn {
                visible: tab.filterText !== ""
                label: "Clear"
                onClicked: tab.filterText = ""
            }
        }

        Repeater {
            model: tab.visibleDefaults
            delegate: Column {
                id: mRow
                required property var modelData
                readonly property string ek: "m:" + modelData.mime
                readonly property bool open: tab.expandedKey === ek
                width: parent ? parent.width : 0
                spacing: Theme.px(4)

                Item {
                    width: parent.width; height: Theme.px(36)
                    Column {
                        anchors { left: parent.left; right: mActions.left; rightMargin: Theme.px(8); verticalCenter: parent.verticalCenter }
                        spacing: 1
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: mRow.modelData.mime
                            color: Theme.pillText
                            font { family: Theme.fontMono; pixelSize: Theme.px(11) }
                        }
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: mRow.modelData.desktop
                            color: Theme.pillDim
                            font { family: Theme.fontMono; pixelSize: Theme.px(9.5) }
                        }
                    }
                    Row {
                        id: mActions
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(5)
                        SettingBtn {
                            label: mRow.modelData.appName + (mRow.open ? "  ▴" : "  ▾")
                            onClicked: tab.toggleExpand(mRow.ek)
                        }
                        Rectangle {
                            width: Theme.px(26); height: Theme.px(26); radius: Theme.px(7)
                            anchors.verticalCenter: parent.verticalCenter
                            color: delMa.containsMouse ? Qt.rgba(Theme.error.r, Theme.error.g, Theme.error.b, 0.22) : Theme.pill
                            border.width: 1; border.color: delMa.containsMouse ? Theme.error : Theme.hairline
                            Text {
                                anchors.centerIn: parent; text: "×"
                                color: delMa.containsMouse ? Theme.error : Theme.pillDim
                                font { family: Theme.fontMono; pixelSize: Theme.px(13); weight: Font.Bold }
                            }
                            MouseArea {
                                id: delMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: tab.removeMime(mRow.modelData.mime)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: mRow.open
                    width: parent.width
                    height: mPickCol.implicitHeight + Theme.px(16)
                    radius: Theme.px(10)
                    color: Theme.pitchCard
                    border.width: 1; border.color: Theme.hairline

                    Column {
                        id: mPickCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.px(8) }
                        spacing: Theme.px(6)

                        Flow {
                            width: parent.width; spacing: Theme.px(6)
                            Repeater {
                                model: {
                                    if (!tab.pickerShowAll) return mRow.modelData.candidates || []
                                    const q = tab.pickerQuery.trim().toLowerCase()
                                    const list = q ? tab.allApps.filter(a => a.name.toLowerCase().includes(q) || a.id.toLowerCase().includes(q)) : tab.allApps
                                    return list.slice(0, 36)
                                }
                                delegate: Rectangle {
                                    id: mChip
                                    required property var modelData
                                    readonly property bool cur: mRow.modelData.desktop === modelData.id
                                    width: mChipLbl.implicitWidth + Theme.px(16)
                                    height: Theme.px(26); radius: Theme.px(7)
                                    color: cur ? Theme.primary : mChipMa.containsMouse ? Theme.pillHi : Theme.pill
                                    border.width: 1; border.color: cur ? Theme.primary : Theme.hairline
                                    Text {
                                        id: mChipLbl; anchors.centerIn: parent
                                        text: mChip.modelData.name
                                        color: cur ? Theme.inkOnPrimary : Theme.pillText
                                        font { family: Theme.fontMono; pixelSize: Theme.px(10.5); weight: cur ? Font.Bold : Font.Normal }
                                    }
                                    MouseArea {
                                        id: mChipMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: tab.setMime(mRow.modelData.mime, mChip.modelData.id)
                                    }
                                }
                            }
                        }

                        Row {
                            spacing: Theme.px(8)
                            SettingField {
                                visible: tab.pickerShowAll
                                width: Theme.px(210); height: Theme.px(26)
                                text: tab.pickerQuery
                                placeholder: "filter all installed apps…"
                                onTextChanged: tab.pickerQuery = text
                                onEscaped: tab.expandedKey = ""
                            }
                            SettingBtn {
                                label: tab.pickerShowAll ? "Compatible only" : "All apps (" + tab.allApps.length + ")"
                                onClicked: { tab.pickerShowAll = !tab.pickerShowAll; tab.pickerQuery = "" }
                            }
                        }
                    }
                }
            }
        }

        SettingBtn {
            visible: !tab.showAllRows && tab.filterText.trim() === "" && tab.filteredDefaults.length > 30
            label: "Show all " + tab.filteredDefaults.length + " rules"
            onClicked: tab.showAllRows = true
        }
    }
}
