// A chat tab built from the tree in [tray.tab].
import QtQuick
import QtQuick.Window
import QtQuick.Layouts

Item {
    id: tab

    property var node
    property var chat: ({})
    property bool fillName: false

    readonly property bool container: typeof node === "object" && node.layout !== undefined
    readonly property string item: typeof node === "string" ? node
        : container ? "" : node.item
    readonly property string when: typeof node === "object" && !container ? node.when : ""
    readonly property bool shown: when === ""
        || (when === "active" && !!chat.active)
        || (when === "pinned" && !!chat.pinned)
        || (when === "unread" && chat.unread > 0)
        || (when === "in_catch" && chat.slot >= 0)
        || (when === "hint" && tilegram.hint && chat.slot >= 0)
    readonly property var colors: tilegram.config.palette
    property int avatarSize: tilegram.config.tray.avatar_size
    property var style: tilegram.config.tray.style
    readonly property string family: style.font !== "" ? style.font : Qt.application.font.family
    readonly property int fontSize: style.font_size

    visible: shown
    implicitWidth: shown && body.item ? body.item.implicitWidth : 0
    implicitHeight: shown && body.item ? body.item.implicitHeight : 0

    Loader {
        id: body
        width: tab.fillName ? tab.width : implicitWidth
        height: tab.fillName ? tab.height : implicitHeight
        sourceComponent: !tab.container ? (({
                avatar: avatar,
                name: name,
                badge: badge,
                dot: dot,
                slot: slot,
            })[tab.item] ?? null)
            : tab.node.layout === "row" ? row
            : tab.node.layout === "column" ? column
            : overlay
    }

    Component {
        id: row
        RowLayout {
            spacing: tab.style.content_spacing
            Repeater {
                model: tab.node.children
                delegate: Loader {
                    required property var modelData
                    readonly property string kind: typeof modelData === "string" ? modelData : (modelData.item || "")
                    Layout.fillWidth: tab.fillName && kind === "name"
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    visible: item ? item.shown : false
                    source: "Tab.qml"
                    onLoaded: {
                        item.node = Qt.binding(() => modelData)
                        item.chat = Qt.binding(() => tab.chat)
                        item.style = Qt.binding(() => tab.style)
                        item.avatarSize = Qt.binding(() => tab.avatarSize)
                        item.fillName = Qt.binding(() => tab.fillName && kind === "name")
                    }
                }
            }
        }
    }

    Component {
        id: column
        Column {
            spacing: 1
            Repeater {
                model: tab.node.children
                delegate: Loader {
                    required property var modelData
                    source: "Tab.qml"
                    onLoaded: {
                        item.node = Qt.binding(() => modelData)
                        item.chat = Qt.binding(() => tab.chat)
                        item.style = Qt.binding(() => tab.style)
                        item.avatarSize = Qt.binding(() => tab.avatarSize)
                    }
                }
            }
        }
    }

    Component {
        id: overlay
        Item {
            id: stack
            implicitWidth: base.item ? base.item.implicitWidth : 0
            implicitHeight: base.item ? base.item.implicitHeight : 0
            Loader {
                id: base
                source: "Tab.qml"
                onLoaded: {
                    item.node = Qt.binding(() => tab.node.children[0])
                    item.chat = Qt.binding(() => tab.chat)
                        item.style = Qt.binding(() => tab.style)
                        item.avatarSize = Qt.binding(() => tab.avatarSize)
                }
            }
            Repeater {
                model: tab.node.children.slice(1)
                delegate: Loader {
                    required property var modelData
                    readonly property string kind: typeof modelData === "string" ? modelData : modelData.item
                    readonly property bool corner: kind === "dot" || kind === "badge"
                    x: stack.width - width + (corner ? 2 : 3)
                    y: corner ? -2 : stack.height - height + 3
                    source: "Tab.qml"
                    onLoaded: {
                        item.node = Qt.binding(() => modelData)
                        item.chat = Qt.binding(() => tab.chat)
                        item.style = Qt.binding(() => tab.style)
                        item.avatarSize = Qt.binding(() => tab.avatarSize)
                    }
                }
            }
        }
    }

    Component {
        id: avatar
        Item {
            implicitWidth: tab.avatarSize
            implicitHeight: tab.avatarSize
            Image {
                anchors.fill: parent
                sourceSize: Qt.size(
                    Math.ceil(tab.avatarSize * Screen.devicePixelRatio),
                    Math.ceil(tab.avatarSize * Screen.devicePixelRatio))
                smooth: true
                source: tab.chat.avatar || ""
            }
        }
    }

    Component {
        id: name
        Item {
            implicitWidth: tab.style.name_max_width > 0
                ? Math.min(label.implicitWidth, tab.style.name_max_width) : label.implicitWidth
            implicitHeight: label.implicitHeight
            Text {
                id: label
                objectName: "trayChatName"
                width: tab.style.name_max_width > 0
                    ? Math.min(parent.width, tab.style.name_max_width) : parent.width
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: tab.chat.name || ""
                color: tab.colors.text
                font.family: tab.family
                font.pixelSize: tab.style.name_font_size || tab.fontSize
                font.weight: tab.style.name_weight
                elide: Text.ElideRight
            }
        }
    }

    Component {
        id: badge
        Rectangle {
            objectName: "trayUnreadBadge"
            implicitWidth: Math.max(implicitHeight, count.implicitWidth + 8)
            implicitHeight: count.implicitHeight + 2
            radius: Math.min(tab.style.badge_radius, height / 2)
            color: tab.colors.accent
            Text {
                id: count
                anchors.centerIn: parent
                text: tab.chat.unread > 99 ? "99+" : String(tab.chat.unread)
                color: tab.colors.canvas.length === 9 ? "#" + tab.colors.canvas.slice(3) : tab.colors.canvas
                font.family: tab.family
                font.pixelSize: tab.fontSize - 2
            }
        }
    }

    Component {
        id: dot
        Rectangle {
            implicitWidth: 7
            implicitHeight: 7
            radius: 3.5
            color: tab.colors.unread
            border.width: 1
            border.color: tab.colors.surface
        }
    }

    Component {
        id: slot
        Rectangle {
            implicitWidth: Math.max(implicitHeight, digit.implicitWidth + 6)
            implicitHeight: digit.implicitHeight + 2
            radius: Math.min(tab.style.badge_radius, height / 2)
            color: tab.colors.accent
            Text {
                id: digit
                anchors.centerIn: parent
                text: tab.chat.slot >= 0 ? String(tab.chat.slot) : ""
                color: "#1b1a18"
                font.family: tab.family
                font.pixelSize: tab.fontSize - 2
                font.bold: true
            }
        }
    }
}
