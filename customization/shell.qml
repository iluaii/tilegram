// Tilegram's built-in shell. To replace it, copy this file to
// ~/.config/tilegram/shell.qml and change it as you like.
//
// Workspace marks the area where Tilegram lays out chat panels.
// The rest of the window belongs to the shell.
import QtQuick
import Tilegram
import Tilegram.Ui

Item {
    id: root

    readonly property var config: tilegram.config
    readonly property string edge: config.tray.edge

    Rectangle {
        anchors.fill: parent
        color: root.config.palette.canvas
    }

    Tray {
        id: tray
        edge: root.edge
    }

    ErrorBanner {
        id: error
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
    }

    // Notifications: remove to keep system ones, or replace with your own.
    Toasts {}

    // Drawers of tray widgets (widget:<name> items).
    Drawer {}

    // Background widgets from [background], under the chat panels.
    Background {
        anchors.fill: area
    }

    Workspace {
        id: area
        anchors.fill: parent
        anchors.topMargin: root.edge === "top" ? tray.thickness : 0
        anchors.leftMargin: root.edge === "left" ? tray.thickness : 0
        anchors.rightMargin: root.edge === "right" ? tray.thickness : 0
        anchors.bottomMargin: (root.edge === "bottom" ? tray.thickness : 0)
            + (error.visible ? error.height : 0)
    }
}
