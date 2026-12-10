// Phosphor: the shell of a green-screen terminal. A tmux-like status line
// on top (folders, load, clock), text tabs of chats at the bottom, an ASCII
// splash on an empty desk and toasts as terminal boxes.
import QtQuick
import Tilegram
import Tilegram.Ui

Item {
    id: root

    readonly property var colors: tilegram.config.palette
    readonly property string mono: "DepartureMono Nerd Font"
    readonly property int line: 22
    property bool blink: true

    // Opaque versions for text on accent backgrounds.
    function solid(color) {
        return color.length === 9 ? "#" + color.slice(3) : color
    }

    Timer {
        interval: 530
        running: true
        repeat: true
        onTriggered: root.blink = !root.blink
    }

    Rectangle {
        anchors.fill: parent
        color: root.colors.canvas
    }

    // An empty desk: the splash.
    Column {
        anchors.centerIn: area
        spacing: 14
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: " _____ _ _                            \n"
                + "|_   _(_) | ___  __ _ _ __ __ _ _ __ ___  \n"
                + "  | | | | |/ _ \\/ _` | '__/ _` | '_ ` _ \\ \n"
                + "  | | | | |  __/ (_| | | | (_| | | | | | |\n"
                + "  |_| |_|_|\\___|\\__, |_|  \\__,_|_| |_| |_|\n"
                + "                |___/                     "
            color: root.colors.accent
            font.family: root.mono
            font.pixelSize: 14
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "READY." + (root.blink ? " █" : "  ")
            color: root.colors.text
            font.family: root.mono
            font.pixelSize: 14
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "click a chat below or press $mod+1…9"
                .replace("$mod", tilegram.config.vars ? (tilegram.config.vars.mod || "ALT") : "ALT")
            color: root.colors.muted
            font.family: root.mono
            font.pixelSize: 12
        }
    }

    // The status line.
    Rectangle {
        id: status
        anchors.left: parent.left
        anchors.right: parent.right
        height: root.line
        color: root.colors.surface

        Row {
            height: parent.height

            Rectangle {
                height: parent.height
                width: brand.implicitWidth + 16
                color: root.colors.accent
                Text {
                    id: brand
                    anchors.centerIn: parent
                    text: "TILEGRAM"
                    color: root.solid(root.colors.canvas)
                    font.family: root.mono
                    font.pixelSize: 13
                    font.bold: true
                }
            }

            Repeater {
                model: tilegram.folders
                delegate: Text {
                    required property var modelData
                    required property int index
                    height: root.line
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 10
                    textFormat: Text.PlainText
                    text: index + ":" + modelData.name + (modelData.active ? "*" : "")
                    color: modelData.active ? root.colors.accent : root.colors.text
                    font.family: root.mono
                    font.pixelSize: 13
                    TapHandler { onTapped: tilegram.dispatch("folder " + modelData.id) }
                }
            }
        }

        SystemStats {
            id: stats
            interval: 2000
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            text: "cpu " + String(Math.round(stats.cpu * 100)).padStart(3, " ") + "%"
                + "  mem " + (stats.memoryTotal > 0
                    ? String(Math.round(stats.memoryUsed / stats.memoryTotal * 100)).padStart(3, " ") + "%"
                    : "  -")
                + "  │ " + Qt.formatTime(clock.now, "hh:mm:ss")
            color: root.colors.text
            font.family: root.mono
            font.pixelSize: 13
            font.features: { "tnum": 1 }
        }

        Timer {
            id: clock
            property date now: new Date()
            interval: 1000
            running: true
            repeat: true
            onTriggered: now = new Date()
        }
    }

    // Chat tabs: [slot]name(unread), the active one inverted.
    Rectangle {
        id: tabs
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.line
        color: root.colors.surface

        Rectangle {
            anchors.top: parent.top
            width: parent.width
            height: 1
            color: root.colors.muted
        }

        Flickable {
            id: tabScroll
            anchors.fill: parent
            contentWidth: tabRow.width
            clip: true
            interactive: false

            // The wheel moves the catch zone ([1]…[0]) along the chats.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                property real collected: 0
                onWheel: wheel => {
                    collected += wheel.angleDelta.y + wheel.angleDelta.x
                    while (Math.abs(collected) >= 120) {
                        tilegram.dispatch(collected < 0 ? "tray_scroll next" : "tray_scroll prev")
                        collected += collected < 0 ? 120 : -120
                    }
                }
            }

            // The chat list is rebuilt on every change: once it settles,
            // scroll so the catch zone ([1]…[0]) and the selection are in view.
            function reveal() {
                const chats = tilegram.chats
                const first = chats.findIndex(chat => chat.slot === 1)
                let last = first
                while (last + 1 < chats.length && chats[last + 1].slot >= 0)
                    ++last
                const index = chats.findIndex(chat => chat.selected)
                tabRow.forceLayout()
                const show = (from, to) => {
                    const a = from >= 0 ? tabItems.itemAt(from) : null
                    const b = to >= 0 ? tabItems.itemAt(to) : null
                    if (!a || !b)
                        return
                    if (b.x + b.width > contentX + width)
                        contentX = b.x + b.width - width
                    if (a.x < contentX)
                        contentX = a.x
                }
                show(first, last)
                show(index, index)
            }
            Connections {
                target: tilegram
                function onChatsChanged() { Qt.callLater(tabScroll.reveal) }
                function onTrayChanged() { Qt.callLater(tabScroll.reveal) }
            }
            onWidthChanged: Qt.callLater(reveal)

            Row {
                id: tabRow
                height: parent.height
                Repeater {
                    id: tabItems
                    model: tilegram.chats
                    delegate: Rectangle {
                        id: tab
                        required property var modelData
                        readonly property var chat: modelData
                        height: root.line
                        width: label.implicitWidth + 14
                        // The catch zone (chats on $mod+1…0) is a dimmer band.
                        color: chat.active ? root.colors.accent
                            : tabHover.hovered ? Qt.alpha(root.colors.accent, 0.25)
                            : chat.slot >= 0 ? Qt.alpha(root.colors.accent, 0.10)
                            : "transparent"

                        HoverHandler { id: tabHover }

                        readonly property bool selected: !!chat.selected

                        // The tray selection ($mod+comma/period, the wheel): underlined.
                        Rectangle {
                            visible: tab.selected
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 2
                            color: tab.chat.active ? root.solid(root.colors.canvas) : root.colors.accent
                        }

                        Text {
                            id: label
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: (chat.slot >= 0 ? "[" + chat.slot + "]" : "")
                                + (chat.pinned ? "^" : "")
                                + (chat.name || "").slice(0, 18)
                                + (chat.unread > 0 ? "(" + chat.unread + ")" : "")
                            color: chat.active ? root.solid(root.colors.canvas)
                                : chat.unread > 0 && !chat.muted ? root.colors.unread
                                : root.colors.text
                            font.family: root.mono
                            font.pixelSize: 13
                        }

                        TapHandler {
                            onTapped: (point, button) => tilegram.openChat(chat.id,
                                point.modifiers & Qt.ShiftModifier ? "replace" : "")
                        }
                    }
                }
            }
        }
    }

    // Toasts as terminal boxes.
    Overlay {
        id: toasts
        readonly property int margin: 8
        width: 380
        height: Math.max(1, column.implicitHeight)
        // An Overlay is moved to its own layer: parent can be null for a moment.
        x: parent ? parent.width - width - margin : 0
        y: parent ? parent.height - tabs.height - height - margin : 0
        visible: items.count > 0

        Component.onCompleted: tilegram.claimToasts()

        ListModel { id: items }

        function remove(key) {
            for (let i = items.count - 1; i >= 0; --i) {
                if (items.get(i).key === key)
                    items.remove(i)
            }
        }

        Connections {
            target: tilegram
            function onToast(toast) {
                toasts.remove(toast.key)
                items.append({
                    key: toast.key,
                    chat: toast.chat,
                    title: toast.title,
                    from: toast.from || "",
                    text: toast.text,
                    canReply: !!toast.canReply,
                    canRead: !!toast.canRead,
                    reactions: (toast.reactions || []).join("|"),
                })
                while (items.count > tilegram.config.notifications.max)
                    items.remove(0)
            }
            function onToastsDismissed(chat) {
                for (let i = items.count - 1; i >= 0; --i) {
                    if (items.get(i).chat === chat)
                        items.remove(i)
                }
            }
        }

        Column {
            id: column
            width: parent.width
            // Room for the first box's title, which sits on its border:
            // the overlay shows only what lies inside its own rectangle.
            topPadding: 8
            spacing: 14

            Repeater {
                model: items
                delegate: Rectangle {
                    id: box
                    required property string key
                    required property string title
                    required property string from
                    required property string text
                    required property bool canReply
                    required property bool canRead
                    required property string reactions
                    property bool replying: false

                    width: column.width
                    // The frame starts half a title lower, so the title in
                    // its top line stays inside the toast.
                    readonly property real lift: Math.ceil(head.implicitHeight / 2)
                    height: body.implicitHeight + 16 + lift
                    color: "transparent"

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: box.lift
                        color: root.colors.canvas
                        border.width: 1
                        border.color: root.colors.accent
                    }

                    Timer {
                        interval: tilegram.config.notifications.timeout_ms
                        running: interval > 0 && !hover.hovered && !box.replying
                        onTriggered: {
                            tilegram.dismissToast(box.key)
                            toasts.remove(box.key)
                        }
                    }
                    HoverHandler { id: hover }

                    // The title sits in the top border, like a window in a TUI.
                    Rectangle {
                        x: 10
                        y: box.lift
                        width: head.implicitWidth + 8
                        height: 1
                        color: root.colors.canvas
                    }
                    Text {
                        id: head
                        x: 14
                        y: box.lift - implicitHeight / 2
                        textFormat: Text.PlainText
                        text: box.title
                        color: root.colors.accent
                        font.family: root.mono
                        font.pixelSize: 12
                    }

                    Column {
                        id: body
                        x: 10
                        y: 10 + box.lift
                        width: parent.width - 20
                        spacing: 6

                        Text {
                            width: parent.width
                            textFormat: Text.PlainText
                            text: "> " + (box.from !== "" ? box.from + ": " : "") + box.text
                            color: root.colors.text
                            font.family: root.mono
                            font.pixelSize: 13
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            TapHandler {
                                onTapped: {
                                    tilegram.openToast(box.key)
                                    toasts.remove(box.key)
                                }
                            }
                        }

                        Row {
                            visible: !box.replying
                            spacing: 14
                            Repeater {
                                model: [
                                    { label: "[r]eply", shown: box.canReply, run: () => {
                                        box.replying = true
                                        input.forceActiveFocus()
                                    } },
                                    { label: "[m]ark read", shown: box.canRead, run: () => {
                                        tilegram.readToast(box.key)
                                        toasts.remove(box.key)
                                    } },
                                    { label: "[x]", shown: true, run: () => {
                                        tilegram.dismissToast(box.key)
                                        toasts.remove(box.key)
                                    } },
                                ]
                                delegate: Text {
                                    required property var modelData
                                    visible: modelData.shown
                                    text: modelData.label
                                    color: action.hovered ? root.colors.accent : root.colors.muted
                                    font.family: root.mono
                                    font.pixelSize: 12
                                    HoverHandler { id: action }
                                    TapHandler { onTapped: modelData.run() }
                                }
                            }
                            Repeater {
                                model: box.reactions === "" ? [] : box.reactions.split("|")
                                delegate: Text {
                                    required property string modelData
                                    // Telegram's heart is a bare U+2764: ask for the color glyph.
                                    text: modelData.endsWith("\uFE0F") ? modelData : modelData + "\uFE0F"
                                    font.pixelSize: 12
                                    TapHandler { onTapped: tilegram.reactToast(box.key, modelData) }
                                }
                            }
                        }

                        Row {
                            visible: box.replying
                            spacing: 4
                            Text {
                                text: "$"
                                color: root.colors.accent
                                font.family: root.mono
                                font.pixelSize: 13
                            }
                            TextInput {
                                id: input
                                width: body.width - 16
                                color: root.colors.text
                                font.family: root.mono
                                font.pixelSize: 13
                                cursorDelegate: Rectangle {
                                    width: 7
                                    color: root.colors.accent
                                    visible: root.blink
                                }
                                Keys.onReturnPressed: {
                                    if (text.trim() !== "")
                                        tilegram.replyToast(box.key, text)
                                    toasts.remove(box.key)
                                    tilegram.releaseFocus()
                                }
                                Keys.onEscapePressed: {
                                    box.replying = false
                                    text = ""
                                    tilegram.releaseFocus()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ErrorBanner {
        id: error
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: tabs.top
    }

    Workspace {
        id: area
        anchors.fill: parent
        anchors.topMargin: status.height
        anchors.bottomMargin: tabs.height + (error.visible ? error.height : 0)
    }
}
