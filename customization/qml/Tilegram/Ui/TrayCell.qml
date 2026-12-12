// A tray item: a chat, folder, divider, spacer, gap between islands,
// settings, chat list, theme menu, mode switch, desk numbers or a widget
// with a drawer.
import QtQuick
import QtQuick.Layouts

Item {
    id: cell
    objectName: "trayCell"

    required property var entry
    property bool vertical: false
    property bool stretch: false
    property bool sidebar: false
    // Width of a gap item: the space between two islands.
    property int gapSize: 12

    readonly property string kind: entry.kind
    readonly property var item: entry.item || ({})
    readonly property var config: tilegram.config
    readonly property var colors: config.palette
    property int avatarSize: config.tray.avatar_size
    property var style: config.tray.style
    readonly property string family: style.font !== "" ? style.font : Qt.application.font.family
    readonly property int fontSize: style.font_size
    readonly property bool clickable: kind !== "divider" && kind !== "spacer"
        && kind !== "gap" && kind !== "desks"
    readonly property bool button: kind === "settings" || kind === "mode"
        || kind === "list" || kind === "theme"
    // A chat open as a panel on the current desk.
    readonly property bool open: kind === "chat"
        && tilegram.tiles.some(tile => String(tile.id) === String(item.id))
    // The arrows mark the ends of the displayed window, independently of slots.
    readonly property bool before: !!item.has_before
    readonly property bool after: !!item.has_after
    // Desk numbers show only when more than the first desk is occupied.
    readonly property bool deskless: kind === "desks"
        && tilegram.desks.length <= 1
        && (tilegram.desks.length === 0 || tilegram.desks[0].number === 1)
    readonly property bool line: kind === "divider"

    implicitWidth: line ? (vertical ? avatarSize : style.divider_width)
        : kind === "spacer" ? style.spacer_size
        : kind === "gap" ? (vertical ? 1 : gapSize)
        : body.implicitWidth + 2 * style.item_padding
    implicitHeight: line ? (vertical ? style.divider_width : avatarSize)
        : kind === "spacer" ? style.spacer_size
        : kind === "gap" ? (vertical ? gapSize : 1)
        : body.implicitHeight + 2 * style.item_padding
    // In a tray that spans its whole edge, items fill it across.
    Layout.fillWidth: vertical && stretch && !line
    Layout.fillHeight: !vertical && style.stretch_items && !line
    Layout.alignment: Qt.AlignCenter
    visible: !deskless

    Component.onCompleted: if (kind === "widget") Drawers.place(item.name, cell)

    Rectangle {
        anchors.fill: parent
        radius: cell.style.item_radius
        color: cell.item.selected || (cell.kind === "widget" && Drawers.name === cell.item.name)
            ? Qt.alpha(cell.colors.accent, 0.16)
            : mouse.containsMouse && cell.clickable ? Qt.alpha(cell.colors.text, 0.10)
            : "transparent"
        // The tray selection ($mod+comma/period, the wheel) gets a ring.
        border.width: cell.item.selected ? 1 : 0
        border.color: cell.colors.accent
        Behavior on color { ColorAnimation { duration: cell.config.animation.duration_ms } }
    }

    // Arrows at the ends of the catch zone when the list goes on.
    Text {
        visible: cell.before || cell.after
        text: cell.vertical ? (cell.before ? "▴" : "▾") : (cell.before ? "‹" : "›")
        color: Qt.alpha(cell.colors.text, 0.5)
        font.family: cell.family
        font.pixelSize: cell.fontSize
        x: cell.vertical ? Math.round((cell.width - width) / 2)
            : cell.before ? -width - 1 : cell.width + 1
        y: !cell.vertical ? Math.round((cell.height - height) / 2)
            : cell.before ? -height + 2 : cell.height - 2
    }

    Rectangle {
        anchors.fill: parent
        visible: cell.line
        color: cell.colors.accent
        opacity: 0.5
    }

    Loader {
        id: body
        readonly property string alignment: cell.style.item_alignment
        width: cell.sidebar && (cell.kind === "chat" || cell.kind === "folder")
            ? Math.max(0, cell.width - 2 * cell.style.item_padding) : implicitWidth
        x: cell.sidebar && (cell.kind === "chat" || cell.kind === "folder") ? cell.style.item_padding
            : cell.vertical && alignment === "start" ? cell.style.item_padding
            : cell.vertical && alignment === "end" ? parent.width - width - cell.style.item_padding
            : Math.round((parent.width - width) / 2)
        y: !cell.vertical && alignment === "start" ? cell.style.item_padding
            : !cell.vertical && alignment === "end" ? parent.height - height - cell.style.item_padding
            : Math.round((parent.height - height) / 2)
        sourceComponent: cell.kind === "chat" ? chat
            : cell.kind === "folder" ? folder
            : cell.button ? glyph
            : cell.kind === "desks" ? desks
            : cell.kind === "widget" ? widget
            : null
    }

    Component {
        id: chat
        Tab {
            node: cell.config.tray.tab
            style: cell.style
            avatarSize: cell.avatarSize
            chat: cell.item
            fillName: cell.sidebar
        }
    }

    Component {
        id: folder
        RowLayout {
            spacing: cell.style.item_padding
            Text {
                visible: cell.item.slot >= 0
                text: String(cell.item.slot)
                color: cell.colors.accent
                font.family: cell.family
                font.pixelSize: cell.fontSize - 2
                Layout.alignment: Qt.AlignVCenter
            }
            Text {
                Layout.fillWidth: cell.sidebar
                Layout.minimumWidth: 0
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: cell.item.name
                color: cell.colors.text
                font.family: cell.family
                font.pixelSize: cell.fontSize
            }
        }
    }

    Component {
        id: desks
        Grid {
            flow: cell.vertical ? Grid.TopToBottom : Grid.LeftToRight
            rows: cell.vertical ? -1 : 1
            columns: cell.vertical ? 1 : -1
            spacing: 2
            Repeater {
                model: tilegram.desks
                delegate: Rectangle {
                    required property var modelData
                    width: Math.max(16, number.implicitWidth + 8)
                    height: 16
                    radius: Math.max(0, cell.style.item_radius - 1)
                    color: modelData.active ? Qt.alpha(cell.colors.accent, 0.22)
                        : deskMouse.containsMouse ? Qt.alpha(cell.colors.text, 0.09)
                        : "transparent"
                    Text {
                        id: number
                        anchors.centerIn: parent
                        text: String(parent.modelData.number)
                        color: parent.modelData.active ? cell.colors.accent
                            : parent.modelData.count > 0 ? cell.colors.text
                            : cell.colors.muted
                        font.family: cell.family
                        font.pixelSize: cell.fontSize - 1
                    }
                    MouseArea {
                        id: deskMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: tilegram.dispatch("desk " + parent.modelData.number)
                    }
                }
            }
        }
    }

    // A widget in the tray: its tray look (widgets/<name>.bar.qml) or a letter.
    Component {
        id: widget
        Item {
            objectName: "trayWidget_" + cell.item.name
            readonly property url bar: tilegram.widgetUrl(cell.item.name, "bar")
            implicitWidth: bar.toString() !== "" ? barLoader.implicitWidth : letter.implicitWidth
            implicitHeight: Math.max(cell.avatarSize * 0.7,
                bar.toString() !== "" ? barLoader.implicitHeight : letter.implicitHeight)
            Loader {
                id: barLoader
                anchors.centerIn: parent
                source: parent.bar
                onLoaded: {
                    if ("options" in item)
                        item.options = Qt.binding(() => (tilegram.config.widgets || {})[cell.item.name] || ({}))
                    // A widget may show a different look along a vertical tray.
                    if ("vertical" in item)
                        item.vertical = Qt.binding(() => cell.vertical)
                }
            }
            Text {
                id: letter
                anchors.centerIn: parent
                visible: parent.bar.toString() === ""
                text: (cell.item.name || "").charAt(0).toUpperCase()
                color: Drawers.name === cell.item.name ? cell.colors.accent : cell.colors.text
                font.family: cell.family
                font.pixelSize: cell.fontSize + 1
                font.bold: true
            }
        }
    }

    Component {
        id: glyph
        // The mode button shows where it switches to: from chats to folders and back.
        Icon {
            name: cell.kind === "settings" ? "settings"
                : cell.kind === "list" ? "list"
                : cell.kind === "theme" ? "theme"
                : tilegram.folderMode ? "chats"
                : "folders"
            size: cell.style.icon_size
            color: mouse.containsMouse ? cell.colors.accent : cell.colors.text
        }
    }

    // Under a chat: a long accent bar for the focused one, a short one for
    // chats open as panels.
    Rectangle {
        readonly property real extent: cell.item.active ? Math.max(0, Math.min(cell.style.indicator_length, (cell.vertical ? cell.height : cell.width) - 2 * cell.style.indicator_width))
            : cell.open ? 5 : 0
        visible: extent > 0
        color: cell.colors.accent
        opacity: cell.item.active ? 1 : 0.7
        radius: 1
        width: cell.vertical ? cell.style.indicator_width : extent
        height: cell.vertical ? extent : cell.style.indicator_width
        x: cell.vertical ? parent.width - cell.style.indicator_width : Math.round((parent.width - width) / 2)
        y: cell.vertical ? Math.round((parent.height - height) / 2) : parent.height - cell.style.indicator_width
        Behavior on width {
            enabled: !cell.vertical
            NumberAnimation { duration: cell.config.animation.duration_ms }
        }
        Behavior on height {
            enabled: cell.vertical
            NumberAnimation { duration: cell.config.animation.duration_ms }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: cell.clickable
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onContainsMouseChanged: {
            if (cell.kind === "widget" && cell.config.drawer.open === "hover")
                Drawers.hover(cell.item.name, containsMouse, cell.config.drawer.open_delay_ms > 0)
        }
        onClicked: event => {
            if (cell.kind === "widget") {
                Drawers.toggle(cell.item.name)
                return
            }
            const other = event.button === Qt.MiddleButton
                || (event.modifiers & Qt.ShiftModifier)
            const split = cell.config.workspace.open === "split"
            // A plain click on a chat that is on the desk closes it,
            // wherever it is.
            const mode = other ? (split ? " replace" : " split") : " toggle_any"
            if (cell.kind === "chat")
                tilegram.dispatch("open " + cell.item.id + mode)
            else if (cell.kind === "folder")
                tilegram.dispatch("folder " + cell.item.id)
            else if (cell.kind === "settings")
                tilegram.dispatch("settings")
            else if (cell.kind === "list")
                tilegram.dispatch("chat_list")
            else if (cell.kind === "theme")
                tilegram.dispatch("theme_menu")
            else
                tilegram.dispatch("tray_mode")
        }
    }
}
