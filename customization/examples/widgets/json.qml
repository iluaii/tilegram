// Fields from any JSON over HTTP: repository stars, a rate, a service status.
// An example of XMLHttpRequest in a widget.
// [widgets.json]
// url = "https://api.github.com/repos/telegramdesktop/tdesktop"
// interval_min = 30
// title = "tdesktop"
// fields = [
//     { label = "Stars", path = "stargazers_count" },
//     { label = "Issues", path = "open_issues_count" },
//     { label = "Pushed", path = "pushed_at" },
// ]
// path — keys joined by dots, list indices too: "items.0.name".
import QtQuick

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette
    property var payload: null
    property string error: ""

    implicitWidth: 280
    implicitHeight: 60 + Math.max(1, fields.length) * 26
    color: filled ? colors.surface : "transparent"

    readonly property var fields: options.fields || [{ label: "Value", path: "" }]

    function pick(object, path) {
        let value = object
        for (const key of (path || "").split(".").filter(part => part.length)) {
            if (value === null || value === undefined)
                return undefined
            value = value[key]
        }
        return value
    }

    function load() {
        if (!root.options.url) {
            root.error = "Set url in [widgets.json]"
            return
        }
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return
            if (request.status !== 200) {
                root.error = "HTTP " + request.status
                return
            }
            try {
                root.payload = JSON.parse(request.responseText)
                root.error = ""
            } catch (e) {
                root.error = "Not JSON"
            }
        }
        request.open("GET", root.options.url)
        request.send()
    }

    Timer {
        interval: Math.max(1, root.options.interval_min || 30) * 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.load()
    }

    Text {
        x: 14
        y: 10
        text: root.options.title || "JSON"
        color: root.colors.accent
        font.pixelSize: 12
        font.bold: true
    }

    Column {
        x: 14
        y: 34
        width: parent.width - 28
        spacing: 6

        Text {
            visible: root.error !== ""
            text: root.error
            color: root.colors.unread
            font.pixelSize: 12
        }

        Repeater {
            model: root.error === "" ? root.fields : []
            delegate: Item {
                required property var modelData
                width: root.width - 28
                height: 20

                Text {
                    text: modelData.label || modelData.path
                    color: root.colors.muted
                    font.pixelSize: 12
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * 0.6
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: {
                        const value = root.payload === null ? undefined : root.pick(root.payload, modelData.path)
                        return value === undefined ? "…" : String(value)
                    }
                    color: root.colors.text
                    font.pixelSize: 13
                    font.bold: true
                    font.features: { "tnum": 1 }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.load()
    }
}
