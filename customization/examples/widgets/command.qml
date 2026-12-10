// A command's output, refreshed on a timer: uptime, git status, weather
// from curl, anything. An example of the Process type.
// [widgets.command]
// command = "uptime -p"        # a string for sh -c (cmd /c on Windows)
// interval_s = 10              # 0 — only on click
// title = "Uptime"
import QtQuick
import Tilegram

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette
    readonly property string command: options.command || "uptime"
    readonly property int interval: options.interval_s === undefined ? 10 : options.interval_s

    implicitWidth: 320
    implicitHeight: 160
    color: filled ? colors.surface : "transparent"

    Process {
        id: process
        command: Qt.platform.os === "windows"
            ? ["cmd", "/c", root.command]
            : ["sh", "-c", root.command]
        onExited: (code, output) => {
            text.text = output.trim() || ("exit code " + code)
            text.color = code === 0 ? root.colors.text : root.colors.unread
        }
    }

    Timer {
        interval: Math.max(1, root.interval) * 1000
        running: root.interval > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: process.start()
    }
    Component.onCompleted: if (root.interval <= 0) process.start()

    Text {
        id: title
        x: 14
        y: 10
        text: root.options.title || root.command
        color: root.colors.accent
        font.pixelSize: 12
        font.bold: true
        elide: Text.ElideRight
        width: parent.width - 28
    }

    Text {
        id: text
        anchors.fill: parent
        anchors.topMargin: 32
        anchors.margins: 14
        text: "…"
        color: root.colors.text
        font.family: "monospace"
        font.pixelSize: 12
        wrapMode: Text.WrapAnywhere
        elide: Text.ElideRight
    }

    MouseArea {
        anchors.fill: parent
        onClicked: process.start()
    }
}
