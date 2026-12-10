// Themed notification toasts, settings in [notifications].
// A click on a toast opens the chat, Reply opens a reply field right in the
// toast (Enter sends, Esc closes), Mark as read marks the chat read
// and removes its toasts, an emoji puts that reaction on the message (a
// second click takes it back). While the mouse is over a toast or a reply is
// being typed in it, the toast stays.
//
// Your own shell can place Toasts {} anywhere or write its own:
// claimToasts() on load, signals tilegram.onToast(toast) and
// tilegram.onToastsDismissed(chat), actions openToast(key),
// replyToast(key, text), reactToast(key, emoji), readToast(key),
// dismissToast(key).
import QtQuick
import Tilegram

Overlay {
    id: toasts

    readonly property var settings: tilegram.config.notifications
    readonly property var colors: tilegram.config.palette
    readonly property bool atTop: settings.position.startsWith("top")
    readonly property bool atLeft: settings.position.endsWith("left")
    readonly property int margin: 12
    // At the top, toasts must not overlap the tray.
    readonly property int trayOffset: atTop && tilegram.config.tray.edge === "top"
        ? tilegram.config.tray.style.size : 0
    readonly property int duration: tilegram.config.animation.duration_ms * 2
    readonly property string family: settings.font !== "" ? settings.font : Qt.application.font.family
    readonly property int fontSize: settings.font_size

    width: settings.width
    height: Math.max(1, column.implicitHeight)
    x: atLeft || !parent ? margin : parent.width - width - margin
    y: atTop || !parent ? margin + trayOffset : parent.height - height - margin
    visible: items.count > 0

    Component.onCompleted: tilegram.claimToasts()

    ListModel {
        id: items
    }

    function remove(key) {
        for (let i = items.count - 1; i >= 0; --i) {
            if (items.get(i).key === key)
                items.remove(i)
        }
    }

    // The whole chat is read: its other toasts aren't needed anymore.
    function markRead(key, chat) {
        tilegram.readToast(key)
        for (let i = items.count - 1; i >= 0; --i) {
            const item = items.get(i)
            if (item.chat !== chat)
                continue
            if (item.key !== key)
                tilegram.dismissToast(item.key)
            items.remove(i)
        }
    }

    Connections {
        target: tilegram
        function onToast(toast) {
            toasts.remove(toast.key)
            const entry = {
                key: toast.key,
                chat: toast.chat,
                title: toast.title,
                from: toast.from || "",
                text: toast.text,
                avatar: toast.avatar || "",
                canReply: !!toast.canReply,
                canRead: !!toast.canRead,
                // A ListModel turns arrays into nested models: keep a string.
                reactions: (toast.reactions || []).join("|"),
            }
            // A new toast goes closer to the window edge, older ones move away from it.
            if (toasts.atTop)
                items.insert(0, entry)
            else
                items.append(entry)
            while (items.count > toasts.settings.max)
                items.remove(toasts.atTop ? items.count - 1 : 0)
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
        spacing: 8

        move: Transition {
            NumberAnimation { properties: "y"; duration: toasts.duration; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: items
            delegate: Rectangle {
                id: card

                required property string key
                required property string chat
                required property string title
                required property string from
                required property string text
                required property string avatar
                required property bool canReply
                required property bool canRead
                required property string reactions
                // The reaction put from this toast, empty — none.
                property string reacted: ""
                property bool replying: false
                readonly property bool held: hover.hovered || replying

                width: column.width
                height: content.implicitHeight + 20
                radius: toasts.settings.radius
                color: toasts.colors.surface
                border.width: 1
                border.color: held ? toasts.colors.accent : toasts.colors.muted

                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity {
                    NumberAnimation { duration: toasts.duration; easing.type: Easing.OutCubic }
                }

                HoverHandler {
                    id: hover
                }

                Timer {
                    interval: toasts.settings.timeout_ms
                    running: interval > 0 && !card.held
                    onTriggered: toasts.remove(card.key)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        tilegram.openToast(card.key)
                        toasts.remove(card.key)
                    }
                }

                Image {
                    id: picture
                    x: 10
                    y: 10
                    width: 36
                    height: 36
                    source: card.avatar
                    sourceSize: Qt.size(72, 72)
                    smooth: true
                    visible: card.avatar !== ""
                }

                Column {
                    id: content
                    x: picture.visible ? picture.x + picture.width + 10 : 12
                    y: 10
                    width: card.width - x - 12
                    spacing: 3

                    Item {
                        width: parent.width
                        height: titleText.implicitHeight

                        Text {
                            id: titleText
                            width: parent.width - close.width - 6
                            textFormat: Text.PlainText
                            text: card.title
                            color: toasts.colors.text
                            font.family: toasts.family
                            font.pixelSize: toasts.fontSize + 1
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            id: close
                            anchors.right: parent.right
                            text: "✕"
                            color: closeMouse.containsMouse ? toasts.colors.accent : toasts.colors.text
                            opacity: card.held ? 0.9 : 0
                            font.family: toasts.family
                            font.pixelSize: toasts.fontSize - 1
                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                onClicked: {
                                    tilegram.dismissToast(card.key)
                                    toasts.remove(card.key)
                                }
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        visible: card.from !== ""
                        textFormat: Text.PlainText
                        text: card.from
                        color: toasts.colors.accent
                        font.family: toasts.family
                        font.pixelSize: toasts.fontSize
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        textFormat: Text.PlainText
                        text: card.text
                        color: toasts.colors.text
                        opacity: 0.85
                        font.family: toasts.family
                        font.pixelSize: toasts.fontSize
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                    }

                    Row {
                        visible: (card.canReply || card.canRead || card.reactions !== "") && !card.replying
                        spacing: 14
                        topPadding: 3

                        Text {
                            visible: card.canReply
                            text: "Reply"
                            color: replyMouse.containsMouse ? toasts.colors.accent : toasts.colors.text
                            opacity: card.held ? 0.9 : 0.5
                            font.family: toasts.family
                            font.pixelSize: toasts.fontSize - 1

                            MouseArea {
                                id: replyMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                onClicked: {
                                    card.replying = true
                                    input.forceActiveFocus()
                                }
                            }
                        }

                        Text {
                            visible: card.canRead
                            text: "Mark as read"
                            color: readMouse.containsMouse ? toasts.colors.accent : toasts.colors.text
                            opacity: card.held ? 0.9 : 0.5
                            font.family: toasts.family
                            font.pixelSize: toasts.fontSize - 1

                            MouseArea {
                                id: readMouse
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                onClicked: toasts.markRead(card.key, card.chat)
                            }
                        }

                        Row {
                            spacing: 2
                        Repeater {
                            model: card.reactions === "" ? [] : card.reactions.split("|")
                            delegate: Rectangle {
                                id: reaction
                                required property string modelData
                                readonly property bool chosen: card.reacted === modelData
                                width: emoji.implicitWidth + 8
                                height: emoji.implicitHeight + 2
                                radius: Math.min(toasts.settings.button_radius, height / 2)
                                color: chosen
                                    ? Qt.alpha(toasts.colors.accent, 0.3)
                                    : reactMouse.containsMouse
                                    ? Qt.alpha(toasts.colors.text, 0.1)
                                    : "transparent"
                                opacity: card.held || chosen ? 1 : 0.6

                                Text {
                                    id: emoji
                                    anchors.centerIn: parent
                                    // Telegram's heart is a bare U+2764: ask for the color glyph.
                                    text: reaction.modelData.endsWith("\uFE0F")
                                        ? reaction.modelData
                                        : reaction.modelData + "\uFE0F"
                                    font.family: toasts.family
                                    font.pixelSize: toasts.fontSize
                                }

                                MouseArea {
                                    id: reactMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        // Telegram toggles: the same emoji again takes it back,
                                        // another one replaces it.
                                        tilegram.reactToast(card.key, reaction.modelData)
                                        card.reacted = reaction.chosen ? "" : reaction.modelData
                                    }
                                }
                            }
                        }
                        }
                    }

                    Rectangle {
                        visible: card.replying
                        width: parent.width
                        height: input.implicitHeight + 12
                        radius: toasts.settings.button_radius
                        color: Qt.alpha(toasts.colors.text, 0.08)
                        border.width: 1
                        border.color: input.activeFocus ? toasts.colors.accent : toasts.colors.muted

                        TextInput {
                            id: input
                            anchors.fill: parent
                            anchors.margins: 6
                            color: toasts.colors.text
                            selectionColor: toasts.colors.accent
                            font.family: toasts.family
                            font.pixelSize: toasts.fontSize
                            clip: true

                            Text {
                                anchors.fill: parent
                                visible: !input.text && !input.activeFocus
                                text: "Message…"
                                color: toasts.colors.text
                                opacity: 0.4
                                font: input.font
                            }

                            Keys.onReturnPressed: send()
                            Keys.onEnterPressed: send()
                            Keys.onEscapePressed: {
                                card.replying = false
                                text = ""
                                tilegram.releaseFocus()
                            }

                            function send() {
                                if (!text.trim())
                                    return
                                tilegram.replyToast(card.key, text)
                                toasts.remove(card.key)
                                tilegram.releaseFocus()
                            }
                        }
                    }
                }
            }
        }
    }
}
