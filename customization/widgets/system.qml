// System monitor: CPU, memory and network with one-minute graphs.
// Fits a tile (`widget system`), a tray drawer (`widget:system`)
// and the background ([background] widgets = ["system"]). Settings in
// [widgets.system]: interval_ms, history_s, show = ["cpu", "memory", "network"].
import QtQuick
import Tilegram

Rectangle {
    id: root

    // false — no card of its own: on the background and in a tray drawer.
    property bool filled: true
    property var options: ({})
    readonly property var show: options.show || ["cpu", "memory", "network"]
    readonly property var colors: tilegram.config.palette
    readonly property int points: Math.max(2, Math.round((options.history_s || 60) * 1000 / stats.interval))
    property var cpuHistory: []
    property var networkHistory: []

    implicitWidth: 320
    implicitHeight: Math.max(1, show.length) * 92 - 6
    color: filled ? colors.surface : "transparent"

    function push(list, value) {
        const next = list.concat([value])
        return next.length > points ? next.slice(next.length - points) : next
    }
    function bytes(value) {
        const units = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (value >= 1024 && i < units.length - 1) {
            value /= 1024
            ++i
        }
        return (value >= 100 || i === 0 ? value.toFixed(0) : value.toFixed(1)) + " " + units[i]
    }

    SystemStats {
        id: stats
        interval: root.options.interval_ms || 1000
        onUpdated: {
            root.cpuHistory = root.push(root.cpuHistory, cpu)
            root.networkHistory = root.push(root.networkHistory, download + upload)
        }
    }

    component Meter: Item {
        id: meter

        property string title
        property string value
        property string detail
        property var history: []
        // Lower bound of the graph scale: quiet values don't stretch to the
        // full height, but don't stick to the bottom either.
        property real scale: 1
        // 0…1 — a fill bar instead of a graph.
        property real fraction: -1
        property color tint: root.colors.accent

        width: parent.width
        height: 78

        Text {
            id: label
            text: meter.title
            color: root.colors.text
            opacity: 0.6
            font.pixelSize: 11
        }
        Text {
            anchors.right: parent.right
            anchors.baseline: label.baseline
            text: meter.detail
            color: root.colors.text
            opacity: 0.6
            font.pixelSize: 11
        }
        Text {
            id: big
            y: label.height + 2
            text: meter.value
            color: root.colors.text
            font.pixelSize: 20
            font.weight: Font.DemiBold
        }
        Rectangle {
            visible: meter.fraction >= 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            height: 8
            radius: 4
            color: Qt.alpha(root.colors.text, 0.12)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, meter.fraction))
                height: parent.height
                radius: parent.radius
                color: meter.tint
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
        Canvas {
            id: graph
            visible: meter.fraction < 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: parent.height - big.y - big.height - 4
            onWidthChanged: requestPaint()
            Connections {
                target: meter
                function onHistoryChanged() { graph.requestPaint() }
            }
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const list = meter.history
                if (list.length < 2)
                    return
                const step = width / (root.points - 1)
                const start = width - (list.length - 1) * step
                const top = Math.max(meter.scale, ...list)
                const at = i => height - 1 - (list[i] / top) * (height - 2)
                ctx.beginPath()
                ctx.moveTo(start, height)
                for (let i = 0; i < list.length; ++i)
                    ctx.lineTo(start + i * step, at(i))
                ctx.lineTo(width, height)
                ctx.closePath()
                ctx.fillStyle = Qt.alpha(meter.tint, 0.18)
                ctx.fill()
                ctx.beginPath()
                for (let i = 0; i < list.length; ++i)
                    i ? ctx.lineTo(start + i * step, at(i)) : ctx.moveTo(start, at(i))
                ctx.lineWidth = 1.5
                ctx.strokeStyle = meter.tint
                ctx.stroke()
            }
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: root.filled ? 14 : 0
        spacing: 14

        Text {
            visible: !stats.available
            text: "The system monitor does not support this system yet"
            color: root.colors.text
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: 12
        }

        Meter {
            visible: stats.available && root.show.includes("cpu")
            title: "CPU"
            value: Math.round(stats.cpu * 100) + "%"
            history: root.cpuHistory
            scale: 0.25
        }
        Meter {
            visible: stats.available && root.show.includes("memory")
            title: "Memory"
            value: root.bytes(stats.memoryUsed)
            detail: "of " + root.bytes(stats.memoryTotal)
            fraction: stats.memoryTotal > 0 ? stats.memoryUsed / stats.memoryTotal : 0
            tint: root.colors.text
        }
        Meter {
            visible: stats.available && root.show.includes("network")
            title: "Network"
            value: "↓ " + root.bytes(stats.download) + "/s"
            detail: "↑ " + root.bytes(stats.upload) + "/s"
            history: root.networkHistory
            // So that a quiet network isn't drawn as spikes.
            scale: 64 * 1024
            tint: root.colors.unread
        }
    }
}
