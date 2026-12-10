// Battery charge and state from UPower over the system D-Bus (Linux).
// Updates the moment UPower announces a change, without polling.
// An example of the DBus type: getAllProperties and watch.
// No settings.
import QtQuick
import Tilegram

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette
    property real percent: -1
    property int state: 0
    property string error: ""

    readonly property string service: "org.freedesktop.UPower"
    readonly property string path: "/org/freedesktop/UPower/devices/DisplayDevice"
    readonly property string device: "org.freedesktop.UPower.Device"
    // UPower's states: 1 charging, 2 discharging, 4 full, 5 pending charge.
    readonly property var states: ["", "Charging", "On battery", "Empty", "Full",
        "Waiting to charge", "Waiting to discharge"]

    implicitWidth: 220
    implicitHeight: 72
    color: filled ? colors.surface : "transparent"

    function load() {
        bus.getAllProperties(service, path, device, (props, error) => {
            if (error !== "") {
                root.error = "No UPower: " + error
                return
            }
            root.error = props.IsPresent === false ? "No battery" : ""
            root.percent = props.Percentage
            root.state = props.State
        })
    }

    DBus {
        id: bus
        bus: "system"
        // PropertiesChanged(interface, changed, invalidated).
        onSignalReceived: (member, args) => {
            if (args[0] !== root.device)
                return
            const changed = args[1]
            if (changed.Percentage !== undefined)
                root.percent = changed.Percentage
            if (changed.State !== undefined)
                root.state = changed.State
        }
        Component.onCompleted: {
            watch(root.service, root.path, "org.freedesktop.DBus.Properties", "PropertiesChanged")
            root.load()
        }
    }

    Text {
        x: 14
        y: 10
        text: root.error !== "" ? root.error
            : root.percent < 0 ? "…"
            : Math.round(root.percent) + "%"
        color: root.error !== "" ? root.colors.unread : root.colors.text
        font.pixelSize: root.error !== "" ? 12 : 22
        font.bold: true
        font.features: { "tnum": 1 }
    }

    Text {
        x: 14
        y: 42
        visible: root.error === ""
        text: root.states[root.state] || ""
        color: root.colors.muted
        font.pixelSize: 12
    }

    Rectangle {
        visible: root.error === "" && root.percent >= 0
        x: 14
        y: root.height - 10
        width: (root.width - 28) * Math.max(0, root.percent) / 100
        height: 3
        radius: 1.5
        color: root.percent < 15 && root.state === 2 ? root.colors.unread : root.colors.accent
    }
}
