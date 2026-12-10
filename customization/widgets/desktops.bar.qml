// Compositor workspaces in the tray: dots for occupied ones, the current
// one stretched. A click on a dot switches.
import QtQuick
import Tilegram
import Tilegram.Ui

Row {
    id: bar

    property var options: ({})
    readonly property var colors: tilegram.config.palette

    spacing: 4

    Compositor {
        id: compositor
        kind: bar.options.compositor || "auto"
    }

    Text {
        visible: !compositor.available
        text: "—"
        color: bar.colors.text
        font.pixelSize: 12
    }

    Repeater {
        model: compositor.available ? compositor.count : 0
        delegate: Rectangle {
            required property int index
            readonly property bool current: index === compositor.current
            readonly property bool busy: compositor.occupied.includes(index)
            visible: current || busy || compositor.urgent.includes(index)
            anchors.verticalCenter: parent.verticalCenter
            width: current ? 16 : 7
            height: 7
            radius: 3.5
            color: compositor.urgent.includes(index) ? bar.colors.unread
                : current ? bar.colors.accent
                : Qt.alpha(bar.colors.text, 0.5)
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                onClicked: compositor.view(parent.index)
            }
        }
    }
}
