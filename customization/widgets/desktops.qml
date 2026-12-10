// Compositor workspaces (fwm, Hyprland): which is open, which have windows,
// which need attention; a click switches. Settings in
// [widgets.desktops]: compositor = "auto" | "fwm" | "hyprland".
import QtQuick
import Tilegram
import Tilegram.Ui

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette

    implicitWidth: 300
    implicitHeight: 150
    color: filled ? colors.surface : "transparent"

    Compositor {
        id: compositor
        kind: root.options.compositor || "auto"
    }

    Column {
        anchors.centerIn: parent
        spacing: 12
        width: parent.width - 28

        Text {
            width: parent.width
            text: compositor.available
                ? (compositor.focused || "Desktop " + compositor.label(compositor.current))
                : "No compositor found: fwm and Hyprland are supported"
            color: root.colors.text
            opacity: compositor.available ? 0.7 : 1
            elide: Text.ElideRight
            wrapMode: compositor.available ? Text.NoWrap : Text.Wrap
            font.pixelSize: 12
        }

        Grid {
            visible: compositor.available
            columns: 5
            spacing: 8
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: compositor.count
                delegate: Rectangle {
                    required property int index
                    readonly property bool current: index === compositor.current
                    readonly property bool busy: compositor.occupied.includes(index)
                    readonly property bool urgent: compositor.urgent.includes(index)

                    width: 44
                    height: 34
                    radius: 8
                    color: current ? root.colors.accent
                        : mouse.containsMouse ? Qt.alpha(root.colors.text, 0.12)
                        : Qt.alpha(root.colors.text, busy ? 0.07 : 0.03)
                    border.width: urgent ? 2 : 0
                    border.color: root.colors.unread
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: compositor.label(parent.index)
                        color: parent.current ? root.colors.surface : root.colors.text
                        opacity: parent.current || parent.busy ? 1 : 0.4
                        font.pixelSize: 13
                        font.bold: parent.current
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: compositor.view(parent.index)
                    }
                }
            }
        }
    }
}
