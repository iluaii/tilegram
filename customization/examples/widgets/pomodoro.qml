// Pomodoro: 25 minutes of work, 5 of rest, then a system notification
// by a command. Click — start and pause, right click — reset.
// [widgets.pomodoro]
// work_min = 25
// break_min = 5
// notify = "notify-send Tilegram"   # the text is appended; "" — no notification
import QtQuick
import Tilegram

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette
    readonly property int workSeconds: (options.work_min || 25) * 60
    readonly property int breakSeconds: (options.break_min || 5) * 60
    property bool resting: false
    property bool running: false
    property int remaining: workSeconds
    readonly property int total: resting ? breakSeconds : workSeconds

    implicitWidth: 220
    implicitHeight: 220
    color: filled ? colors.surface : "transparent"

    Process {
        id: notify
    }

    function finish() {
        const text = root.resting ? "Break is over" : "Time for a break"
        const command = root.options.notify === undefined
            ? (Qt.platform.os === "windows" ? "" : "notify-send Tilegram")
            : root.options.notify
        if (command) {
            notify.command = ["sh", "-c", command + " '" + text + "'"]
            notify.start()
        }
        root.resting = !root.resting
        root.remaining = root.total
    }

    Timer {
        interval: 1000
        running: root.running
        repeat: true
        onTriggered: {
            root.remaining -= 1
            if (root.remaining <= 0)
                root.finish()
        }
    }

    Canvas {
        id: ring
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) - 40
        height: width
        property real progress: 1 - root.remaining / root.total
        onProgressChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const r = width / 2 - 4
            ctx.lineWidth = 6
            ctx.lineCap = "round"
            ctx.strokeStyle = Qt.alpha(root.colors.text, 0.1)
            ctx.beginPath()
            ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI)
            ctx.stroke()
            ctx.strokeStyle = root.resting ? root.colors.muted : root.colors.accent
            ctx.beginPath()
            ctx.arc(width / 2, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * progress)
            ctx.stroke()
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.floor(root.remaining / 60) + ":" + String(root.remaining % 60).padStart(2, "0")
            color: root.colors.text
            font.pixelSize: 32
            font.bold: true
            font.features: { "tnum": 1 }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (root.resting ? "Break" : "Focus") + (root.running ? "" : " · paused")
            color: root.colors.muted
            font.pixelSize: 12
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.running = false
                root.resting = false
                root.remaining = root.workSeconds
            } else {
                root.running = !root.running
            }
        }
    }
}
