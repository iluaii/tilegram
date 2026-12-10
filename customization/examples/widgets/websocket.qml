// A live WebSocket feed: your own daemon, Home Assistant, a bot or a public
// stream. With numbers (a price, a temperature) it shows the latest value
// and a chart, with text — the latest messages. An example of WebSocket.
// [widgets.websocket]
// url = "wss://stream.binance.com:9443/ws/btcusdt@miniTicker"
// title = "BTC/USDT"
// field = "c"          # optional: this field of JSON messages
// decimals = 2         # optional: digits after the point for numbers
// hello = '{"type":"subscribe"}'   # optional: sent after each connect
// headers = { Authorization = "Bearer …" }   # optional
// Put "widget:websocket" into tray.chats: websocket.bar.qml is its tray look.
import QtQuick
import Tilegram

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette
    readonly property int decimals: options.decimals ?? 2

    property var values: []
    property string latest: ""
    readonly property bool numeric: values.length > 0
    readonly property real first: numeric ? values[0] : 0
    readonly property real last: numeric ? values[values.length - 1] : 0
    readonly property real low: numeric ? Math.min(...values) : 0
    readonly property real high: numeric ? Math.max(...values) : 0

    implicitWidth: 300
    implicitHeight: numeric ? 170 : 200
    color: filled ? colors.surface : "transparent"

    function format(value) {
        return Number(value).toLocaleString(Qt.locale("en_US"), "f", decimals)
    }

    function show(message) {
        let text = message
        if (root.options.field) {
            try {
                const value = JSON.parse(message)[root.options.field]
                if (value === undefined)
                    return
                text = String(value)
            } catch (e) {
            }
        }
        const number = Number(text)
        if (text.trim() !== "" && isFinite(number)) {
            // The last 120 values: two minutes of a once-a-second feed.
            const next = root.values.concat([number])
            root.values = next.length > 120 ? next.slice(next.length - 120) : next
            chart.requestPaint()
        } else {
            lines.insert(0, { line: text })
            while (lines.count > 30)
                lines.remove(lines.count - 1)
        }
        root.latest = text
    }

    ListModel { id: lines }

    WebSocket {
        id: socket
        url: root.options.url || ""
        headers: root.options.headers || ({})
        onConnectedChanged: if (connected && root.options.hello) send(root.options.hello)
        onReceived: message => root.show(message)
    }

    Row {
        x: 16
        y: 14
        spacing: 7

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: 6
            radius: 3
            color: socket.connected ? root.colors.accent : root.colors.unread
        }

        Text {
            text: root.options.title || "WebSocket"
            color: root.colors.muted
            font.pixelSize: 12
            font.bold: true
        }
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 14
        width: parent.width * 0.5
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        visible: !socket.connected
        text: !root.options.url ? "url in [widgets.websocket]"
            : socket.errorString !== "" ? socket.errorString
            : "connecting…"
        color: root.colors.unread
        font.pixelSize: 11
    }

    // Numbers: the value, the change over the chart and the chart.
    Item {
        visible: root.numeric
        anchors.fill: parent
        anchors.margins: 16
        anchors.topMargin: 36

        Text {
            id: value
            text: root.format(root.last)
            color: root.colors.text
            font.pixelSize: 26
            font.bold: true
            font.features: { "tnum": 1 }
        }

        Text {
            anchors.left: value.right
            anchors.leftMargin: 10
            anchors.baseline: value.baseline
            readonly property real change: root.first !== 0 ? (root.last - root.first) / root.first * 100 : 0
            text: (change >= 0 ? "▲ " : "▼ ") + Math.abs(change).toFixed(2) + "%"
            color: change >= 0 ? root.colors.accent : root.colors.unread
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }

        Canvas {
            id: chart
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: value.bottom
            anchors.topMargin: 10
            anchors.bottom: range.top
            anchors.bottomMargin: 6
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const list = root.values
                if (list.length < 2)
                    return
                const span = Math.max(root.high - root.low, 1e-9)
                const step = width / (list.length - 1)
                const y = v => height - 2 - (v - root.low) / span * (height - 4)
                ctx.beginPath()
                ctx.moveTo(0, y(list[0]))
                for (let i = 1; i < list.length; ++i)
                    ctx.lineTo(i * step, y(list[i]))
                ctx.strokeStyle = root.colors.accent
                ctx.lineWidth = 1.5
                ctx.lineJoin = "round"
                ctx.stroke()
                ctx.lineTo(width, height)
                ctx.lineTo(0, height)
                ctx.closePath()
                ctx.fillStyle = Qt.alpha(root.colors.accent, 0.12)
                ctx.fill()
            }
        }

        Text {
            id: range
            anchors.bottom: parent.bottom
            text: "low " + root.format(root.low) + "   high " + root.format(root.high)
            color: root.colors.muted
            font.pixelSize: 11
            font.features: { "tnum": 1 }
        }
    }

    // Text: the latest messages, newest on top.
    ListView {
        visible: !root.numeric
        x: 16
        y: 38
        width: parent.width - 32
        height: parent.height - 50
        clip: true
        spacing: 6
        model: lines
        delegate: Text {
            required property string line
            width: ListView.view.width
            text: line
            color: root.colors.text
            font.pixelSize: 12
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }
    }
}
