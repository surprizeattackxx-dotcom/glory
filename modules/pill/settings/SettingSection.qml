import QtQuick
import qs.core

Text {
    width: parent ? parent.width : 0
    topPadding: Theme.px(10)
    bottomPadding: Theme.px(2)
    color: Theme.primary
    font { family: Theme.fontMono; pixelSize: Theme.px(10); weight: Font.Bold; letterSpacing: Theme.px(1.2); capitalization: Font.AllUppercase }
}
