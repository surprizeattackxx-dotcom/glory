import QtQuick
import qs.core

// One wallpaper, either the live scene or an image. `ready` says it can be shown/captured.
Item {
    id: slot
    required property var screenObj
    property var desc: null            // { kind: "scene" | "image", path }
    property bool hero: false
    property real t: 0
    readonly property bool isImage: desc !== null && desc.kind === "image"
    readonly property bool ready: desc === null ? false : isImage ? img.status === Image.Ready : true

    Loader {
        anchors.fill: parent
        active: slot.desc !== null && slot.desc.kind === "scene"
        sourceComponent: SpaceScene { screenObj: slot.screenObj; hero: slot.hero; t: slot.t }
    }
    Image {
        id: img
        anchors.fill: parent
        visible: slot.isImage
        asynchronous: true
        cache: false
        source: slot.isImage ? "file://" + slot.desc.path : ""
        // decode at screen size, not file size
        sourceSize: slot.screenObj ? Qt.size(slot.screenObj.width, slot.screenObj.height) : Qt.size(3840, 2160)
        fillMode: Image.PreserveAspectCrop
    }
}
