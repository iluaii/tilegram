// System monitor in the tray: two bars — CPU and memory — and the CPU
// percentage. Hover to slide out the full monitor.
// [widgets.system] bar_text = false hides the percentage.
import QtQuick
import Tilegram

Row {
    id: bar

    readonly property var colors: tilegram.config.palette
    readonly property int size: tilegram.config.tray.avatar_size
    property var options: ({})

    spacing: 3

    SystemStats {
        id: stats
        interval: 2000
    }

    Repeater {
        model: [
            stats.cpu,
            stats.memoryTotal > 0 ? stats.memoryUsed / stats.memoryTotal : 0,
        ]
        delegate: Rectangle {
            required property real modelData
            required property int index
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: bar.size * 0.7
            radius: 2
            color: Qt.alpha(bar.colors.text, 0.15)

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(2, parent.height * parent.modelData)
                radius: 2
                color: parent.index === 0 ? bar.colors.accent : bar.colors.text
                Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }
        }
    }

    Text {
        visible: bar.options.bar_text !== false
        anchors.verticalCenter: parent.verticalCenter
        leftPadding: 2
        text: Math.round(stats.cpu * 100) + "%"
        color: bar.colors.text
        font.pixelSize: 11
        font.features: { "tnum": 1 }
    }
}
