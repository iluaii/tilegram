// websocket in the tray: the latest value with an up or down arrow. Hover
// to slide out the value with its chart.
import QtQuick
import Tilegram

Row {
    id: bar

    property var options: ({})
    readonly property var colors: tilegram.config.palette
    readonly property int decimals: options.decimals ?? 2
    property real value: NaN
    property real previous: NaN
    property string text: "…"

    spacing: 5

    WebSocket {
        url: bar.options.url || ""
        headers: bar.options.headers || ({})
        onConnectedChanged: if (connected && bar.options.hello) send(bar.options.hello)
        onReceived: message => {
            let text = message
            if (bar.options.field) {
                try {
                    const value = JSON.parse(message)[bar.options.field]
                    if (value === undefined)
                        return
                    text = String(value)
                } catch (e) {
                }
            }
            const number = Number(text)
            if (text.trim() !== "" && isFinite(number)) {
                if (number !== bar.value) {
                    bar.previous = bar.value
                    bar.value = number
                }
                bar.text = number.toLocaleString(Qt.locale("en_US"), "f", bar.decimals)
            } else {
                bar.text = text
            }
        }
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: !!bar.options.title
        text: (bar.options.title || "").split("/")[0]
        color: Qt.alpha(bar.colors.text, 0.55)
        font.pixelSize: 11
        font.bold: true
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: bar.text
        color: bar.colors.text
        font.pixelSize: 11
        font.features: { "tnum": 1 }
        elide: Text.ElideRight
        width: Math.min(implicitWidth, 140)
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: !isNaN(bar.previous)
        text: bar.value >= bar.previous ? "▲" : "▼"
        color: bar.value >= bar.previous ? bar.colors.accent : bar.colors.unread
        font.pixelSize: 8
    }
}
