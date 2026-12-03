import QtQuick

// Thin router for the three pill islands so each instance only loads its own modules.
Item {
    id: root
    required property string screenName
    property string part: "center"
    property int page: 0

    signal statsHover(bool on, Item anchor)
    signal weatherHover(bool on, Item anchor)
    signal trayMenu(var item, Item anchor)
    signal wsHover(var ws, Item anchor)
    signal winMenu(var toplevel, Item anchor)

    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    implicitHeight: loader.item ? loader.item.implicitHeight : 0

    Loader {
        id: loader
        anchors.centerIn: parent
        source: root.part === "left" ? "LeftIsland.qml" : root.part === "right" ? "RightIsland.qml" : "CenterIsland.qml"
        onLoaded: {
            item.screenName = Qt.binding(() => root.screenName)
            if (root.part === "center") {
                item.page = Qt.binding(() => root.page)
            } else if (root.part === "left") {
                item.wsHover.connect(root.wsHover)
                item.winMenu.connect(root.winMenu)
            } else if (root.part === "right") {
                item.statsHover.connect(root.statsHover)
                item.weatherHover.connect(root.weatherHover)
                item.trayMenu.connect(root.trayMenu)
            }
        }
    }
}
