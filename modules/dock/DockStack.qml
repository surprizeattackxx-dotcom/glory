import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.components

// The Downloads stack of the Tahoe dock: click the folder and the newest files fan out in an arc above it
// (macOS "Fan"), or open as a glass grid (macOS "Grid"). Settings: dockStack = fan | grid | auto
// (auto = fan up to 12 items, like macOS's Automatic). Click a file to open it; the top button opens the folder.
Item {
    id: st
    anchors.fill: parent
    property bool open: false
    property real anchorX: 0              // centre of the Downloads icon (window coordinates)
    property real baseY: 0                // top of the dock glass
    property var hostScreen: null
    property real hostWinY: 0
    signal closed()

    readonly property string dir: Quickshell.env("HOME") + "/Downloads"
    readonly property int fanMax: 12
    readonly property string view: Config.s.dockStack === "grid" ? "grid"
        : Config.s.dockStack === "fan" ? "fan" : (nFiles <= fanMax ? "fan" : "grid")

    // FolderListModel's count doesn't always notify after a background load: mirror it on rowsInserted/removed
    property int nFiles: 0
    Connections { target: files
        function onRowsInserted() { st.nFiles = files.count }
        function onRowsRemoved() { st.nFiles = files.count }
        function onModelReset() { st.nFiles = files.count }
        function onStatusChanged() { st.nFiles = files.count } }
    FolderListModel {
        id: files
        folder: "file://" + st.dir
        showDirs: true; showDirsFirst: false; showHidden: false; showDotAndDotDot: false
        sortField: FolderListModel.Time           // newest first
    }

    // icon for a file: a thumbnail for pictures, else its MIME-ish icon from the theme
    readonly property var pics: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "avif"]
    function iconFor(name, isDir, suffix) {
        if (isDir) return Quickshell.iconPath("folder", "folder")
        const s = (suffix || "").toLowerCase()
        const map = { pdf: "application-pdf", zip: "application-zip", rar: "application-x-rar", "7z": "application-x-7z-compressed",
            tar: "application-x-tar", gz: "application-x-tar", xz: "application-x-tar", zst: "application-x-tar", bz2: "application-x-tar",
            iso: "application-x-cd-image", img: "application-x-cd-image", appimage: "application-x-executable", deb: "package-x-generic",
            rpm: "package-x-generic", exe: "application-x-ms-dos-executable", msi: "application-x-msi", sh: "application-x-shellscript",
            py: "text-x-python", txt: "text-x-generic", log: "text-x-generic", conf: "text-x-generic", csv: "text-csv", md: "text-markdown", json: "application-json", html: "text-html",
            mp4: "video-x-generic", mkv: "video-x-generic", webm: "video-x-generic", mov: "video-x-generic",
            mp3: "audio-x-generic", flac: "audio-x-generic", wav: "audio-x-generic", ogg: "audio-x-generic",
            ttf: "font-x-generic", otf: "font-x-generic", torrent: "application-x-bittorrent", svg: "image-svg+xml" }
        return Quickshell.iconPath(map[s] ?? "unknown", true) || Quickshell.iconPath("text-x-generic", "unknown")
    }
    function openPath(p) { Quickshell.execDetached(["gio", "open", p]); st.closed() }
    function openDir() { openPath(st.dir) }

    component FileIcon: Item {
        id: fi
        property string path: ""
        property string name: ""
        property bool isDir: false
        property string suffix: ""
        readonly property bool pic: !isDir && st.pics.indexOf(suffix.toLowerCase()) >= 0
        IconImage { anchors.fill: parent; visible: !fi.pic || th.status !== Image.Ready; source: st.iconFor(fi.name, fi.isDir, fi.suffix) }
        Image { id: th; anchors.fill: parent; visible: fi.pic; source: fi.pic && st.open ? "file://" + fi.path : ""
            fillMode: Image.PreserveAspectFit; asynchronous: true; sourceSize: Qt.size(Theme.t(96), Theme.t(96)) }
    }

    // ---- fan ---------------------------------------------------------------------------------
    property real p: 0                    // 0 closed .. 1 out
    Behavior on p { SpringAnimation { spring: 3.4; damping: 0.36; epsilon: 0.002 } }
    onOpenChanged: { nFiles = files.count; p = open ? 1 : 0 }
    readonly property bool fanOn: view === "fan" && (open || p > 0.01)
    // as many as fit under the top of the screen (macOS shortens the fan on small screens too), keeping a slot for the button
    readonly property int fanFit: Math.max(3, Math.floor((baseY - Theme.t(60)) / step) - 1)
    readonly property int fanN: Math.min(nFiles, fanMax, fanFit)
    readonly property real step: Theme.t(50)
    // the arc bows right as it climbs: about one icon width at the top, whatever the fan's height
    readonly property real fanH: Theme.t(36) + step * fanN
    readonly property real fanR: fanH * fanH / (2 * Theme.t(46))
    function fanPos(i) {             // icon centre for slot i (0 = newest, bottom)
        const h = Theme.t(36) + step * i
        return Qt.point(anchorX + h * h / (2 * fanR), baseY - h)
    }

    Repeater {
        id: fanRep
        model: st.fanOn ? files : null
        delegate: MouseArea {
            id: fanItem
            required property int index
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            required property string fileSuffix
            visible: index < st.fanN
            readonly property real k: Math.max(0, Math.min(1, st.p * 1.5 - index * 0.04))
            readonly property point to: st.fanPos(index)
            readonly property real ic: Theme.t(42)
            width: ic + lab.width + Theme.t(10); height: ic
            x: st.anchorX + (to.x - st.anchorX) * k - width + ic / 2
            y: st.baseY + (to.y - st.baseY) * k - ic / 2
            opacity: k
            rotation: Math.atan((st.baseY - to.y) / st.fanR) * 57.3 * 0.8
            transformOrigin: Item.Right
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: st.openPath(filePath)
            Rectangle {
                id: lab
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(Theme.t(230), lt.implicitWidth + Theme.t(20)); height: Theme.t(24); radius: height / 2
                color: fanItem.containsMouse ? "#0a84ff" : Qt.rgba(0.12, 0.13, 0.14, 0.82)
                border.width: fanItem.containsMouse ? 0 : 1; border.color: Qt.rgba(1, 1, 1, 0.12)
                Text { id: lt; anchors.centerIn: parent; width: Math.min(implicitWidth, Theme.t(210)); elide: Text.ElideMiddle
                    text: fanItem.fileName; color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(13) } }
            }
            FileIcon { x: lab.width + Theme.t(10); width: fanItem.ic; height: width
                path: fanItem.filePath; name: fanItem.fileName; isDir: fanItem.fileIsDir; suffix: fanItem.fileSuffix
                scale: fanItem.containsMouse ? 1.08 : 1; Behavior on scale { NumberAnimation { duration: 90 } } }
        }
    }
    // top of the fan: open the folder (or "N more")
    MouseArea {
        id: fanTop
        visible: st.fanOn
        readonly property point to: st.fanPos(st.fanN)
        readonly property real k: Math.max(0, Math.min(1, st.p * 1.5 - st.fanN * 0.04))
        readonly property real ic: Theme.t(40)
        width: ic + ftl.width + Theme.t(10); height: ic
        x: st.anchorX + (to.x - st.anchorX) * k - width + ic / 2 + Theme.t(4)
        y: st.baseY + (to.y - st.baseY) * k - ic / 2
        opacity: k
        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: st.openDir()
        Rectangle {
            id: ftl
            anchors.verticalCenter: parent.verticalCenter
            width: ftt.implicitWidth + Theme.t(20); height: Theme.t(24); radius: height / 2
            color: fanTop.containsMouse ? "#0a84ff" : Qt.rgba(0.12, 0.13, 0.14, 0.82)
            border.width: fanTop.containsMouse ? 0 : 1; border.color: Qt.rgba(1, 1, 1, 0.12)
            Text { id: ftt; anchors.centerIn: parent; color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(13) }
                text: st.nFiles > st.fanN ? (st.nFiles - st.fanN) + " More in Files" : "Open in Files" }
        }
        Rectangle {
            x: ftl.width + Theme.t(10); width: fanTop.ic; height: width; radius: width / 2
            color: Qt.rgba(0.12, 0.13, 0.14, 0.82); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.2)
            Glyph { anchors.centerIn: parent; text: "\uf061"; size: Theme.t(15); color: "white"; rotation: -45 }
        }
    }

    // ---- grid ----------------------------------------------------------------------------------
    readonly property bool gridOn: view === "grid" && (open || p > 0.01)
    Item {
        id: grid
        visible: st.gridOn
        readonly property int cols: Math.max(3, Math.min(6, Math.ceil(Math.sqrt(st.nFiles * 1.4))))
        readonly property real cellW: Theme.t(92)
        readonly property real cellH: Theme.t(96)
        readonly property int rows: Math.max(1, Math.min(4, Math.ceil(st.nFiles / cols)))
        width: cols * cellW + Theme.t(28)
        height: Theme.t(44) + rows * cellH + Theme.t(48)
        x: Math.round(Math.max(Theme.t(8), Math.min(st.width - width - Theme.t(8), st.anchorX - width / 2)))
        y: st.baseY - height - Theme.t(14)
        opacity: st.p
        transform: Scale { origin.x: st.anchorX - grid.x; origin.y: grid.height; xScale: 0.7 + 0.3 * st.p; yScale: xScale }
        TahoeGlass { radius: Theme.t(22); hostScreen: st.hostScreen; hostWinY: st.hostWinY; tick: st.p
            tint: Qt.rgba(0.07, 0.08, 0.10, 1); tintAlpha: 0.55; wash: 0.05 }
        Text { x: Theme.t(18); y: Theme.t(14); text: "Downloads"; color: "white"
            font { family: Theme.fontTahoe; pixelSize: Theme.t(15); weight: Font.DemiBold } }
        GridView {
            id: gv
            x: Theme.t(14); y: Theme.t(44); width: grid.cols * grid.cellW; height: grid.rows * grid.cellH
            cellWidth: grid.cellW; cellHeight: grid.cellH
            clip: true
            model: st.gridOn ? files : null
            boundsBehavior: Flickable.StopAtBounds
            delegate: MouseArea {
                id: gi
                required property string fileName
                required property string filePath
                required property bool fileIsDir
                required property string fileSuffix
                width: grid.cellW; height: grid.cellH
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: st.openPath(filePath)
                Rectangle { anchors.fill: parent; anchors.margins: Theme.t(3); radius: Theme.t(10)
                    color: gi.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent" }
                FileIcon { anchors.horizontalCenter: parent.horizontalCenter; y: Theme.t(8); width: Theme.t(52); height: width
                    path: gi.filePath; name: gi.fileName; isDir: gi.fileIsDir; suffix: gi.fileSuffix }
                Text { anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Theme.t(64) }
                    width: parent.width - Theme.t(8); horizontalAlignment: Text.AlignHCenter
                    maximumLineCount: 2; wrapMode: Text.Wrap; elide: Text.ElideMiddle
                    text: gi.fileName; color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(11) } }
            }
        }
        MouseArea {
            id: gOpen
            anchors { right: parent.right; rightMargin: Theme.t(14); bottom: parent.bottom; bottomMargin: Theme.t(12) }
            width: got.implicitWidth + Theme.t(22); height: Theme.t(26)
            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: st.openDir()
            Rectangle { anchors.fill: parent; radius: height / 2; color: gOpen.containsMouse ? "#0a84ff" : Qt.rgba(1, 1, 1, 0.16) }
            Text { id: got; anchors.centerIn: parent; text: "Open in Files"; color: "white"; font { family: Theme.fontTahoe; pixelSize: Theme.t(12) } }
        }
        Text { anchors { left: parent.left; leftMargin: Theme.t(18); verticalCenter: gOpen.verticalCenter }
            text: st.nFiles + " item" + (st.nFiles === 1 ? "" : "s"); color: Qt.rgba(1, 1, 1, 0.55)
            font { family: Theme.fontTahoe; pixelSize: Theme.t(12) } }
    }

    // test hook
    function stateText() {
        const out = []
        for (let i = 0; i < Math.min(3, files.count); i++) out.push(files.get(i, "fileName"))
        return JSON.stringify({ open: open, view: view, count: nFiles, shown: view === "fan" ? fanN : nFiles, newest: out })
    }
}
