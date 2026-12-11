// System monitor in the tray: two bars — CPU and memory — and the CPU
// percentage. Hover to slide out the full monitor.
// [widgets.system] bar_text = false hides the percentage.
import QtQuick
import Tilegram

Flow {
    id: bar

    property var options: ({})
    // A tray on the left or right edge: the items stack across.
    property bool vertical: false
    readonly property var colors: tilegram.config.palette
    readonly property int size: tilegram.config.tray.avatar_size

    flow: bar.vertical ? Flow.TopToBottom : Flow.LeftToRight
    spacing: 3

    SystemStats {
        id: stats
        interval: 2000
    }

    Row {
        spacing: 3

        Repeater {
            model: [
                stats.cpu,
                stats.memoryTotal > 0 ? stats.memoryUsed / stats.memoryTotal : 0,
            ]
            delegate: Rectangle {
                required property real modelData
                required property int index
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
    }

    // In a vertical tray the bars are the whole look: no room for a label.
    Text {
        visible: !bar.vertical && bar.options.bar_text !== false
        leftPadding: 2
        text: Math.round(stats.cpu * 100) + "%"
        color: bar.colors.text
        font.pixelSize: 11
        font.features: { "tnum": 1 }
    }
}
