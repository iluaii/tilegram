// An error in config.toml or QML. Tilegram keeps running with the last
// correct version until the file is fixed.
import QtQuick

Rectangle {
    visible: tilegram.error !== ""
    height: visible ? label.implicitHeight + 12 : 0
    color: "#e0401c1c"

    Text {
        id: label
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: 6
        text: tilegram.error
        color: "#ffe4e0"
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
}
