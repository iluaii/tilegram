// Widgets behind the workspace, per [background]. Visible where there
// are no chat panels: on an empty desk, in the gaps and through transparent wallpaper.
// A list item is a widget name or { name, position, opacity }; widgets
// with the same position line up in a row.
import QtQuick

Item {
    id: background

    readonly property var settings: tilegram.config.background
    readonly property int margin: 24
    readonly property var entries: settings.widgets.map(entry => typeof entry === "string"
        ? { name: entry, position: settings.position, opacity: 1 }
        : {
            name: entry.name,
            position: entry.position || settings.position,
            opacity: entry.opacity === undefined ? 1 : entry.opacity,
        })

    Repeater {
        model: ["center", "top_left", "top_right", "bottom_left", "bottom_right"]
        delegate: Row {
            id: group
            required property string modelData
            readonly property var items: background.entries.filter(entry => entry.position === modelData)

            spacing: 24
            visible: items.length > 0
            x: modelData.endsWith("left") ? background.margin
                : modelData.endsWith("right") ? background.width - width - background.margin
                : Math.round((background.width - width) / 2)
            y: modelData.startsWith("top") ? background.margin
                : modelData.startsWith("bottom") ? background.height - height - background.margin
                : Math.round((background.height - height) / 2)

            Repeater {
                model: group.items
                delegate: Item {
                    id: card
                    required property var modelData
                    readonly property var options: (tilegram.config.widgets || {})[modelData.name] || ({})
                    readonly property real cardOpacity: background.settings.card_opacity
                    readonly property int pad: cardOpacity > 0 ? 18 : 0
                    readonly property bool note: background.settings.shape === "note"
                    readonly property color fill: Qt.alpha(tilegram.config.palette.surface, cardOpacity)
                    readonly property color stroke: Qt.alpha(tilegram.config.palette.text, 0.08)

                    width: loader.width + 2 * pad
                    height: loader.height + 2 * pad
                    opacity: modelData.opacity

                    Rectangle {
                        anchors.fill: parent
                        visible: !card.note
                        radius: Math.max(10, tilegram.config.chat.radius * 3)
                        color: card.fill
                        border.width: card.cardOpacity > 0 ? 1 : 0
                        border.color: card.stroke
                    }
                    Note {
                        anchors.fill: parent
                        visible: card.note && card.cardOpacity > 0
                        fill: card.fill
                        stroke: card.stroke
                        strokeWidth: 1
                        accent: tilegram.config.palette.accent
                        radius: Math.max(8, tilegram.config.chat.radius)
                        cut: 18
                        corner: background.settings.cut_corner || "top_right"
                    }

                    Loader {
                        id: loader
                        x: card.pad
                        y: card.pad
                        width: card.options.width || (item ? (item.implicitWidth || 320) : 0)
                        height: card.options.height || (item ? (item.implicitHeight || 320) : 0)
                        source: tilegram.widgetUrl(card.modelData.name, "")
                        onLoaded: {
                            if ("filled" in item)
                                item.filled = false
                            if ("options" in item)
                                item.options = Qt.binding(() => card.options)
                        }
                    }
                }
            }
        }
    }
}
