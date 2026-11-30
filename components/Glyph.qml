import QtQuick
import qs.core

// An icon from the Nerd Font (Font Awesome / Material Design blocks).
Text {
    property int size: Theme.px(20)
    color: Theme.text
    font.family: Theme.fontMono
    font.pixelSize: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
    Behavior on color { ColorAnimation { duration: Motion.hover } }
}
