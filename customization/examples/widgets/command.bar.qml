// command in the tray: the first line of output. Put "widget:command"
// into tray.chats or tray.folders, hover — the full output slides out.
import QtQuick
import Tilegram

Text {
    id: bar

    property var options: ({})
    readonly property var colors: tilegram.config.palette
    readonly property string command: options.command || "uptime"

    text: "…"
    color: colors.text
    font.pixelSize: 11
    font.features: { "tnum": 1 }

    Process {
        id: process
        command: Qt.platform.os === "windows"
            ? ["cmd", "/c", bar.command]
            : ["sh", "-c", bar.command]
        onExited: (code, output) => bar.text = output.trim().split("\n")[0] || "—"
    }

    Timer {
        interval: Math.max(1, bar.options.interval_s || 10) * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: process.start()
    }
}
