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
    objectName: "builtInShell"

    readonly property var config: tilegram.config
    readonly property string edge: config.tray.edge
    readonly property var autohide: config.tray.autohide
    property bool revealed: false
    readonly property bool held: tray.resizing || trigger.hovered
        || (autohide.keep_open_on_hover && trayHover.hovered)
        || (autohide.keep_open_on_drawer && Drawers.name !== "")
    property real revealProgress: !autohide.enabled || revealed ? 1 : 0

    Behavior on revealProgress {
        NumberAnimation {
            duration: root.autohide.animation === "none" ? 0 : root.autohide.duration_ms
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.autohide.bezier.concat([1, 1])
        }
    }
    onHeldChanged: {
        if (held) {
            hideTimer.stop()
            if (autohide.enabled && ((autohide.keep_open_on_drawer && Drawers.name !== "")
                    || (autohide.keep_open_on_hover && trayHover.hovered)))
                revealed = true
        } else if (autohide.enabled && revealed) hideTimer.restart()
    }
    onAutohideChanged: {
        if (!autohide.enabled) {
            revealed = false
            revealTimer.stop()
            hideTimer.stop()
        } else if (revealed && !held) hideTimer.restart()
    }
    Timer {
        id: revealTimer
        interval: Math.max(1, root.autohide.reveal_delay_ms)
        onTriggered: if (trigger.hovered) root.revealed = true
    }
    Timer {
        id: hideTimer
        interval: Math.max(1, root.autohide.hide_delay_ms)
        onTriggered: if (!root.held) root.revealed = false
    }
    Connections {
        target: tilegram
        function onTrayAction(name) {
            if (!root.autohide.enabled) return
            if (name === "tray_toggle") {
                revealTimer.stop()
                root.revealed = !root.revealed
            }
            else if (root.autohide.reveal_on_navigation) root.revealed = true
            if (root.revealed && !root.held) hideTimer.restart()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: root.config.palette.canvas
    }

    // The trigger has its own overlay, independent of the moving tray.
    Overlay {
        id: trayLayer
        objectName: "autohideTrayLayer"
        visible: root.autohide.enabled && root.revealProgress > 0
        opacity: root.autohide.animation === "slide_fade" ? Math.max(0, Math.min(1, root.revealProgress)) : 1
        width: tray.width
        height: tray.height
        x: (root.edge === "right" ? root.width - width
            : root.edge === "left" ? 0
            : tray.alignStart ? 0 : tray.alignEnd ? root.width - width
            : Math.round((root.width - width) / 2))
            + (root.edge === "left" ? -width * (1 - root.revealProgress)
            : root.edge === "right" ? width * (1 - root.revealProgress) : 0)
        y: (root.edge === "bottom" ? root.height - height
            : root.edge === "top" ? 0
            : tray.alignStart ? 0 : tray.alignEnd ? root.height - height
            : Math.round((root.height - height) / 2))
            + (root.edge === "top" ? -height * (1 - root.revealProgress)
            : root.edge === "bottom" ? height * (1 - root.revealProgress) : 0)
        onXChanged: if (Drawers.name !== "") Drawers.measure(Drawers.name)
        onYChanged: if (Drawers.name !== "") Drawers.measure(Drawers.name)
    }

    Tray {
        id: tray
        parent: root.autohide.enabled ? trayLayer : root
        layoutParent: root
        overlayHosted: root.autohide.enabled
        edge: root.edge
        HoverHandler { id: trayHover }
    }

    Overlay {
        id: edgeLayer
        objectName: "autohideTrigger"
        visible: root.autohide.enabled
        x: root.edge === "right" ? root.width - width : 0
        y: root.edge === "bottom" ? root.height - height : 0
        width: tray.vertical ? root.autohide.trigger_size : root.width
        height: tray.vertical ? root.height : root.autohide.trigger_size
        HoverHandler {
            id: trigger
            onHoveredChanged: {
                if (hovered && !root.revealed) {
                    if (root.revealProgress > 0) root.revealed = true
                    else revealTimer.restart()
                }
                else if (!hovered) revealTimer.stop()
            }
        }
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
        objectName: "shellWorkspace"
        readonly property real trayMargin: root.autohide.enabled && root.autohide.mode === "overlay" ? 0 : tray.thickness
        anchors.fill: parent
        anchors.topMargin: root.edge === "top" ? area.trayMargin : 0
        anchors.leftMargin: root.edge === "left" ? area.trayMargin : 0
        anchors.rightMargin: root.edge === "right" ? area.trayMargin : 0
        anchors.bottomMargin: (root.edge === "bottom" ? area.trayMargin : 0)
            + (error.visible ? error.height : 0)
    }
}
