import QtQuick
import qs.core
import qs.services

// One row per calendar feed: colour dot (click to cycle), name and counts, on/off switch, remove.
SettingRow {
    id: row
    required property int index
    required property var modelData            // { key, name, total, upcoming, error }
    readonly property bool enabled: Cal.isOn(modelData.key)
    label: modelData.name || ("Calendar " + (index + 1))
    hint: modelData.error ? modelData.error : modelData.upcoming + " upcoming  ·  " + modelData.total + " in the feed" + (modelData.upcoming === 0 ? "  ·  nothing in the next 75 days" : "")

    Row {
        spacing: Theme.px(10)
        Rectangle {
            width: Theme.px(18); height: width; radius: width / 2; anchors.verticalCenter: parent.verticalCenter
            color: Cal.colorOf(row.modelData.key, row.index); opacity: row.enabled ? 1 : 0.35
            border { width: Theme.px(1); color: Theme.wash(0.3) }
            MouseArea {
                anchors.fill: parent; anchors.margins: -Theme.px(4); cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const cur = Cal.palette.indexOf(Cal.colorOf(row.modelData.key, row.index))
                    Cal.setMeta(row.modelData.key, { color: Cal.palette[(cur + 1) % Cal.palette.length] })
                }
            }
        }
        SettingSwitch { anchors.verticalCenter: parent.verticalCenter; on: row.enabled; onToggled: Cal.setMeta(row.modelData.key, { on: !row.enabled }) }
        SettingBtn { visible: !row.modelData.google; anchors.verticalCenter: parent.verticalCenter; label: "Remove"; tint: Theme.error; onClicked: Cal.removeFeed(row.index) }
    }
}
