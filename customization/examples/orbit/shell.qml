// Orbit — an example of a fully custom Tilegram shell.
//
// What it shows:
// - Workspace can go anywhere, the rest of the window is drawn by the shell;
// - tilegram.chatModel, tilegram.folders and tilegram.self — Telegram data;
// - Overlay is drawn above chats: tooltips, notifications, a dashboard;
// - tilegram.onMessage — new incoming messages;
// - tilegram.onShellCommand — your own events from binds: "shell dashboard";
// - Process starts external programs, like in Quickshell.
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Tilegram
import Tilegram.Ui

Item {
    id: root

    readonly property var colors: tilegram.config.palette
    readonly property int duration: tilegram.config.animation.duration_ms
    readonly property int rail: 68
    readonly property int bar: 46
    property bool dashboard: false
    property date now: new Date()

    function unreadTotal() {
        let total = 0
        for (const chat of tilegram.chats)
            if (!chat.muted)
                total += chat.unread
        return total
    }
    function ago(time) {
        if (!time || isNaN(time.getTime()))
            return ""
        const minutes = Math.floor((root.now - time) / 60000)
        return minutes < 1 ? "now"
            : minutes < 60 ? minutes + " min"
            : minutes < 1440 ? Math.floor(minutes / 60) + " h"
            : time.toLocaleDateString(Qt.locale("ru_RU"), "d MMM")
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Connections {
        target: tilegram
        function onShellCommand(name, args) {
            if (name === "dashboard")
                root.dashboard = !root.dashboard
        }
        function onMessage(message) {
            if (!message.muted)
                toasts.push(message)
        }
    }

    // Background: the theme's window color and two slowly drifting accent blobs.
    Rectangle {
        anchors.fill: parent
        color: root.colors.canvas
    }
    Repeater {
        model: 2
        Shape {
            id: blob
            required property int index
            width: root.width * 0.7
            height: width
            opacity: 0.12
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: blob.width / 2
                    centerY: blob.height / 2
                    centerRadius: blob.width / 2
                    focalX: centerX
                    focalY: centerY
                    GradientStop { position: 0.0; color: root.colors.accent }
                    GradientStop { position: 1.0; color: "transparent" }
                }
                PathRectangle { width: blob.width; height: blob.height }
            }
            NumberAnimation on x {
                from: index ? root.width * 0.6 : -root.width * 0.2
                to: index ? root.width * 0.2 : root.width * 0.4
                duration: 40000 + index * 9000
                loops: Animation.Infinite
                easing.type: Easing.InOutSine
            }
            y: index ? root.height * 0.4 : -root.height * 0.3
        }
    }

    // The chat rail.
    Item {
        id: railArea
        width: root.rail
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        Column {
            id: railTop
            anchors.horizontalCenter: parent.horizontalCenter
            y: 10
            spacing: 10

            Image {
                width: 40
                height: 40
                sourceSize: Qt.size(40, 40)
                source: tilegram.self.avatar || ""
                anchors.horizontalCenter: parent.horizontalCenter
            }
            Rectangle {
                width: 28
                height: 2
                radius: 1
                color: root.colors.muted
                opacity: 0.5
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        ListView {
            id: chats
            anchors.top: railTop.bottom
            anchors.topMargin: 10
            anchors.bottom: railBottom.top
            anchors.bottomMargin: 10
            width: parent.width
            clip: true
            spacing: 8
            model: tilegram.chatModel
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: chat
                required property var entry
                width: chats.width
                height: 44

                Rectangle {
                    width: 4
                    radius: 2
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    height: chat.entry.active ? 28 : hover.hovered ? 12 : 0
                    color: root.colors.accent
                    Behavior on height { NumberAnimation { duration: root.duration } }
                }

                Rectangle {
                    id: ring
                    anchors.centerIn: parent
                    width: 46
                    height: 46
                    radius: 23
                    color: "transparent"
                    border.width: chat.entry.unread > 0 ? 2 : 0
                    border.color: chat.entry.muted ? root.colors.muted : root.colors.accent
                }

                Image {
                    anchors.centerIn: parent
                    width: 38
                    height: 38
                    sourceSize: Qt.size(38, 38)
                    source: chat.entry.avatar
                    scale: hover.hovered ? 1.08 : 1
                    Behavior on scale { NumberAnimation { duration: root.duration } }
                }

                Rectangle {
                    visible: chat.entry.online
                    width: 11
                    height: 11
                    radius: 5.5
                    color: "#4cd964"
                    border.width: 2
                    border.color: root.colors.canvas
                    x: ring.x + ring.width - width - 1
                    y: ring.y + ring.height - height - 1
                }

                Rectangle {
                    visible: tilegram.hint && chat.entry.slot >= 0
                    width: 16
                    height: 16
                    radius: 8
                    color: root.colors.accent
                    x: ring.x - 2
                    y: ring.y - 2
                    Text {
                        anchors.centerIn: parent
                        text: chat.entry.slot
                        color: root.colors.canvas
                        font.pixelSize: 10
                        font.bold: true
                    }
                }

                HoverHandler { id: hover }
                TapHandler {
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onTapped: (point, button) => tilegram.dispatch("open " + chat.entry.id
                        + (button === Qt.MiddleButton ? " replace" : " toggle_any"))
                }

                onEntryChanged: if (hover.hovered) tooltip.show(chat)
                Connections {
                    target: hover
                    function onHoveredChanged() {
                        if (hover.hovered)
                            tooltip.show(chat)
                        else if (tooltip.target === chat)
                            tooltip.target = null
                    }
                }
            }
        }

        Column {
            id: railBottom
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Repeater {
                model: [
                    { glyph: "◎", command: "shell dashboard" },
                    { glyph: "⚙", command: "settings" },
                ]
                Rectangle {
                    required property var modelData
                    width: 40
                    height: 40
                    radius: 12
                    color: button.hovered ? Qt.alpha(root.colors.text, 0.08) : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData.glyph
                        color: root.colors.muted
                        font.pixelSize: 18
                    }
                    HoverHandler { id: button }
                    TapHandler { onTapped: tilegram.dispatch(parent.modelData.command) }
                }
            }
        }
    }

    // The bar: folders on the left, unread and the clock on the right.
    Item {
        id: barArea
        anchors.left: railArea.right
        anchors.right: parent.right
        height: root.bar

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 4
            spacing: 6
            Repeater {
                model: tilegram.folders
                Rectangle {
                    required property var modelData
                    height: 28
                    width: label.implicitWidth + 24
                    radius: 14
                    color: modelData.active
                        ? root.colors.accent
                        : chip.hovered ? Qt.alpha(root.colors.text, 0.08) : "transparent"
                    Behavior on color { ColorAnimation { duration: root.duration } }
                    Text {
                        id: label
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: parent.modelData.name
                        color: parent.modelData.active ? root.colors.canvas : root.colors.text
                        font.pixelSize: 13
                    }
                    HoverHandler { id: chip }
                    TapHandler { onTapped: tilegram.selectFolder(parent.modelData.id) }
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14

            Rectangle {
                readonly property int total: root.unreadTotal()
                visible: total > 0
                anchors.verticalCenter: parent.verticalCenter
                height: 22
                width: unread.implicitWidth + 16
                radius: 11
                color: Qt.alpha(root.colors.accent, 0.18)
                Text {
                    id: unread
                    anchors.centerIn: parent
                    text: "● " + parent.total
                    color: root.colors.accent
                    font.pixelSize: 12
                    font.bold: true
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(root.now, "HH:mm")
                color: root.colors.text
                font.pixelSize: 15
                font.bold: true
            }
        }
    }

    Workspace {
        anchors.fill: parent
        anchors.leftMargin: root.rail
        anchors.topMargin: root.bar
        anchors.rightMargin: 6
        anchors.bottomMargin: 6
    }

    // A tooltip with the name and the last message — above the chats.
    Overlay {
        id: tooltip
        property Item target: null
        function show(item) {
            target = item
            const point = item.mapToItem(null, item.width, item.height / 2)
            x = point.x + 6
            y = point.y - height / 2
        }
        visible: target !== null
        width: Math.min(280, tip.implicitWidth + 24)
        height: tip.implicitHeight + 16

        Rectangle {
            anchors.fill: parent
            radius: 10
            color: root.colors.surface
            border.width: 1
            border.color: Qt.alpha(root.colors.muted, 0.4)
        }
        Column {
            id: tip
            x: 12
            y: 8
            width: parent.width - 24
            spacing: 2
            Text {
                width: parent.width
                textFormat: Text.PlainText
                text: tooltip.target ? tooltip.target.entry.name : ""
                color: root.colors.text
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: text !== ""
                textFormat: Text.PlainText
                text: tooltip.target ? tooltip.target.entry.last : ""
                color: root.colors.muted
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    // New message notifications — top right, above the chats.
    Overlay {
        id: toasts
        function push(message) {
            list.insert(0, { message: message })
            if (list.count > 4)
                list.remove(4)
        }
        x: root.width - width - 14
        y: root.bar + 10
        width: 320
        height: column.implicitHeight
        visible: list.count > 0

        ListModel { id: list }

        Column {
            id: column
            width: parent.width
            spacing: 8
            Repeater {
                model: list
                Rectangle {
                    id: toast
                    required property var message
                    required property int index
                    width: column.width
                    height: 62
                    radius: 14
                    color: root.colors.surface
                    border.width: 1
                    border.color: Qt.alpha(root.colors.accent, 0.35)
                    opacity: 0
                    Component.onCompleted: opacity = 1
                    Behavior on opacity { NumberAnimation { duration: root.duration } }

                    Image {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        height: 36
                        sourceSize: Qt.size(36, 36)
                        source: "image://tilegram/" + toast.message.chat + "/n"
                    }
                    Column {
                        x: 58
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 70
                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: toast.message.name
                            color: root.colors.text
                            font.pixelSize: 13
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: (toast.message.from !== toast.message.name
                                ? toast.message.from + ": " : "") + toast.message.text
                            color: root.colors.muted
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                    Timer {
                        interval: 6000
                        running: true
                        onTriggered: list.remove(toast.index)
                    }
                    TapHandler {
                        onTapped: {
                            tilegram.openChat(toast.message.chat)
                            list.remove(toast.index)
                        }
                    }
                }
            }
        }
    }

    // Dashboard: Alt+D or the ◎ button on the rail.
    Overlay {
        id: dash
        anchors.fill: parent
        visible: opacity > 0
        opacity: root.dashboard ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: root.duration } }
        onVisibleChanged: if (visible) {
            backdrop.refresh()
            search.forceActiveFocus()
            uptime.running = true
        }

        // Backdrop is a snapshot of what's under the overlay (chats and shell),
        // MultiEffect blurs it.
        Backdrop {
            id: backdrop
            anchors.fill: parent
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backdrop
            blurEnabled: true
            blur: 1.0
            blurMax: 48
            saturation: -0.2
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha("#000000", 0.3)
            TapHandler { onTapped: root.dashboard = false }
        }

        Rectangle {
            id: card
            width: Math.min(parent.width - 80, 720)
            height: Math.min(parent.height - 80, 460)
            anchors.centerIn: parent
            radius: 20
            color: root.colors.canvas
            border.width: 1
            border.color: Qt.alpha(root.colors.muted, 0.4)
            scale: root.dashboard ? 1 : 0.96
            Behavior on scale { NumberAnimation { duration: root.duration; easing.type: Easing.OutCubic } }
            TapHandler {}

            Keys.onEscapePressed: root.dashboard = false

            Column {
                id: left
                x: 28
                y: 26
                width: 240
                spacing: 4
                Text {
                    text: Qt.formatTime(root.now, "HH:mm")
                    color: root.colors.text
                    font.pixelSize: 56
                    font.weight: Font.Light
                }
                Text {
                    text: root.now.toLocaleDateString(Qt.locale("ru_RU"), "dddd, d MMMM")
                    color: root.colors.muted
                    font.pixelSize: 15
                }
                Item { width: 1; height: 18 }
                Text {
                    textFormat: Text.PlainText
                    text: "Hi, " + (tilegram.self.name || "")
                    color: root.colors.text
                    font.pixelSize: 15
                }
                Text {
                    text: root.unreadTotal() + " unread"
                    color: root.colors.accent
                    font.pixelSize: 15
                }
                Item { width: 1; height: 18 }
                Text {
                    text: uptime.output.trim()
                    color: root.colors.muted
                    font.pixelSize: 12
                    width: parent.width
                    wrapMode: Text.Wrap
                }
                Process {
                    id: uptime
                    command: ["uptime", "-p"]
                }
            }

            TextField {
                id: search
                x: left.x + left.width + 24
                y: 30
                width: card.width - x - 28
                placeholderText: "Search messages…"
                color: root.colors.text
                placeholderTextColor: root.colors.muted
                background: Rectangle {
                    radius: 12
                    color: root.colors.surface
                    border.width: search.activeFocus ? 1 : 0
                    border.color: root.colors.accent
                }
                leftPadding: 14
                topPadding: 10
                bottomPadding: 10
                onAccepted: {
                    tilegram.search(text)
                    text = ""
                    root.dashboard = false
                }
                Keys.onEscapePressed: root.dashboard = false
            }

            Text {
                id: unreadTitle
                x: search.x
                y: search.y + search.height + 22
                text: "Waiting for a reply"
                color: root.colors.muted
                font.pixelSize: 12
                font.bold: true
            }

            ListView {
                x: search.x
                y: unreadTitle.y + unreadTitle.height + 8
                width: search.width
                height: card.height - y - 20
                clip: true
                spacing: 4
                model: tilegram.chats.filter(chat => chat.unread > 0 && !chat.muted)
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    width: ListView.view.width
                    height: 48
                    radius: 12
                    color: rowHover.hovered ? root.colors.surface : "transparent"
                    Image {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        sourceSize: Qt.size(34, 34)
                        source: row.modelData.avatar
                    }
                    Column {
                        x: 52
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 110
                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: row.modelData.name
                            color: root.colors.text
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: row.modelData.last
                            color: root.colors.muted
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.unread + " · " + root.ago(row.modelData.time)
                        color: root.colors.accent
                        font.pixelSize: 12
                    }
                    HoverHandler { id: rowHover }
                    TapHandler {
                        onTapped: {
                            tilegram.openChat(row.modelData.id)
                            root.dashboard = false
                        }
                    }
                }
            }
        }
    }

    ErrorBanner {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
    }
}
