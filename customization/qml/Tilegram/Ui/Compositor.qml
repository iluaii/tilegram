// Compositor workspaces for widgets: fwm and Hyprland over their IPC.
// kind: "auto" (from environment variables), "fwm", "hyprland" or "none".
// Workspaces count from 0, labels follow the keyboard: 1…9, 0.
import QtQuick
import Tilegram

Item {
    id: compositor

    property string kind: "auto"
    readonly property string active: kind !== "auto" ? (kind === "none" ? "" : kind)
        : tilegram.env("HYPRLAND_INSTANCE_SIGNATURE") !== "" ? "hyprland"
        : (tilegram.env("FWM_SOCKET") !== "" || tilegram.env("XDG_CURRENT_DESKTOP").startsWith("fwm")) ? "fwm"
        : ""
    readonly property bool available: active === "fwm" ? fwmEvents.connected
        : active === "hyprland" ? hyprEvents.connected
        : false
    readonly property int count: 10
    // The current workspace, occupied ones and ones needing attention.
    property int current: -1
    property var occupied: []
    property var urgent: []
    property string focused: ""

    function label(index) {
        return String((index + 1) % 10)
    }

    function view(index) {
        if (active === "fwm")
            fwmRequests.request("dispatch view:" + index + "\n")
        else if (active === "hyprland")
            hyprRequests.request("dispatch workspace " + (index + 1))
    }

    function refresh() {
        if (active === "fwm") {
            fwmRequests.request("state\n")
            fwmRequests.request("windows\n")
        } else if (active === "hyprland") {
            hyprRequests.request("j/workspaces")
            hyprRequests.request("j/activeworkspace")
            hyprRequests.request("j/activewindow")
        }
    }

    function parse(text) {
        try {
            return JSON.parse(text)
        } catch (e) {
            return null
        }
    }

    // fwm: a connection per request, a line in reply; the subscription is a
    // separate persistent connection.
    readonly property string fwmPath: tilegram.env("FWM_SOCKET") !== ""
        ? tilegram.env("FWM_SOCKET")
        : "$XDG_RUNTIME_DIR/fwm-$WAYLAND_DISPLAY.sock"

    Socket {
        id: fwmRequests
        stream: false
        path: compositor.active === "fwm" ? compositor.fwmPath : ""
        onReplied: (request, text) => {
            const reply = compositor.parse(text)
            if (!reply || !reply.ok)
                return
            if (Array.isArray(reply.windows)) {
                const desks = []
                for (const item of reply.windows) {
                    if (!desks.includes(item.desktop))
                        desks.push(item.desktop)
                }
                compositor.occupied = desks
            } else if (reply.desktop !== undefined && reply.outputs) {
                compositor.current = reply.desktop
                compositor.urgent = reply.urgent || []
                compositor.focused = reply.focused || ""
            }
        }
    }

    Socket {
        id: fwmEvents
        path: compositor.active === "fwm" ? compositor.fwmPath : ""
        onConnectedChanged: if (connected) {
            send("subscribe desktop,window_open,window_close,window_focus,window_title,urgent")
            compositor.refresh()
        }
        onReceived: line => {
            const event = compositor.parse(line)
            if (!event || !event.event)
                return
            if (event.event === "desktop")
                compositor.current = event.desktop
            refreshTimer.restart()
        }
    }

    // Hyprland: a request is a separate connection, events are "name>>data" lines.
    readonly property string hyprBase: "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/"

    Socket {
        id: hyprRequests
        stream: false
        path: compositor.active === "hyprland" ? compositor.hyprBase + ".socket.sock" : ""
        onReplied: (request, text) => {
            const reply = compositor.parse(text)
            if (!reply)
                return
            if (request === "j/workspaces") {
                compositor.occupied = reply.filter(w => w.windows > 0 && w.id >= 1 && w.id <= 10)
                    .map(w => w.id - 1)
            } else if (request === "j/activeworkspace") {
                compositor.current = reply.id - 1
            } else if (request === "j/activewindow") {
                compositor.focused = reply.title || ""
            }
        }
    }

    Socket {
        id: hyprEvents
        path: compositor.active === "hyprland" ? compositor.hyprBase + ".socket2.sock" : ""
        onConnectedChanged: if (connected) compositor.refresh()
        onReceived: line => {
            refreshTimer.restart()
        }
    }

    // Events come in bursts: one reread per burst.
    Timer {
        id: refreshTimer
        interval: 50
        onTriggered: compositor.refresh()
    }
}
