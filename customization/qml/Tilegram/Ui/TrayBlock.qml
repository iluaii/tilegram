// A separately laid out and scrollable group of existing tray cells.
import QtQuick
import QtQuick.Layouts

Item {
    id: block
    required property string blockName
    required property var options
    property bool vertical: false
    property bool sidebar: false
    readonly property var style: Object.assign({}, tilegram.config.tray.style, options)
    readonly property int padding: options.padding === undefined ? style.padding : options.padding
    readonly property string orientation: options.orientation || (vertical ? "column" : "row")
    readonly property bool alongVertical: orientation === "column" || (orientation === "grid" && vertical)
    readonly property bool scrollable: !!options.scroll
    // Long vertical lists instantiate only the visible cells.
    readonly property bool useList: orientation === "column" && scrollable
    readonly property string alignment: options.align || "start"
    readonly property real titleHeight: title.visible ? title.implicitHeight + style.spacing : 0
    objectName: "trayBlock_" + blockName

    implicitWidth: (useList ? Math.max(grid.implicitWidth, tilegram.config.tray.style.size) : grid.implicitWidth) + 2 * padding
    implicitHeight: (useList ? Math.max(avatarSizeHint, Math.min(list.contentHeight, options.max_height ?? 400)) : grid.implicitHeight) + 2 * padding + titleHeight
    readonly property int avatarSizeHint: (options.avatar_size ?? tilegram.config.tray.avatar_size) + 2 * style.item_padding

    Behavior on implicitWidth {
        enabled: block.initialized
        NumberAnimation { duration: tilegram.config.animation.duration_ms; easing.type: Easing.BezierSpline; easing.bezierCurve: tilegram.config.animation.bezier.concat([1, 1]) }
    }
    Behavior on implicitHeight {
        enabled: block.initialized && !block.options.stretch
        NumberAnimation { duration: tilegram.config.animation.duration_ms; easing.type: Easing.BezierSpline; easing.bezierCurve: tilegram.config.animation.bezier.concat([1, 1]) }
    }
    property bool initialized: false
    Component.onCompleted: initialized = true

    Rectangle {
        anchors.fill: parent
        visible: block.options.background !== false
        color: block.style.fill
        radius: block.style.radius
        border.color: block.style.border
        border.width: block.style.border_width
    }
    Text {
        id: title
        x: block.padding
        y: block.padding
        width: Math.max(0, parent.width - 2 * block.padding)
        visible: !!block.options.title
        text: block.options.title || ""
        color: tilegram.config.palette.text
        font.family: block.style.font || Qt.application.font.family
        font.pixelSize: block.style.font_size
        elide: Text.ElideRight
    }
    Flickable {
        id: viewport
        visible: !block.useList
        x: block.padding
        y: block.padding + block.titleHeight
        width: Math.max(0, parent.width - 2 * block.padding)
        height: Math.max(0, parent.height - 2 * block.padding - block.titleHeight)
        contentWidth: Math.max(width, grid.width)
        contentHeight: Math.max(height, grid.height)
        flickableDirection: block.alongVertical ? Flickable.VerticalFlick : Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: false
        clip: true

        GridLayout {
            id: grid
            width: block.orientation === "row" && !block.scrollable ? viewport.width
                : block.sidebar && block.orientation !== "row" ? viewport.width : implicitWidth
            height: implicitHeight
            x: width >= viewport.width ? 0 : block.alignment === "end" ? viewport.width - width
                : block.alignment === "center" ? (viewport.width - width) / 2 : 0
            y: height >= viewport.height ? 0 : block.alignment === "end" ? viewport.height - height
                : block.alignment === "center" ? (viewport.height - height) / 2 : 0
            flow: block.orientation === "column" ? GridLayout.TopToBottom : GridLayout.LeftToRight
            columns: block.orientation === "column" ? 1
                : block.orientation === "row" ? -1 : (block.options.columns || (block.options.rows ? -1 : 1))
            rows: block.orientation === "row" ? 1
                : block.orientation === "column" ? -1 : (block.options.rows || -1)
            rowSpacing: block.style.spacing
            columnSpacing: block.style.spacing
            Repeater {
                model: block.useList ? null : tilegram.trayBlockModel(block.blockName)
                delegate: TrayCell {
                    vertical: block.vertical
                    clip: block.orientation === "row" && !block.scrollable
                    sidebar: block.sidebar && block.orientation === "column"
                    stretch: sidebar
                    style: block.style
                    avatarSize: block.options.avatar_size === undefined
                        ? tilegram.config.tray.avatar_size : block.options.avatar_size
                    Layout.minimumWidth: sidebar || (block.orientation === "row" && !block.scrollable) ? 0 : implicitWidth
                    Layout.fillWidth: block.orientation === "row" && !block.scrollable ? true : sidebar
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property real collected: 0
            onWheel: wheel => {
                const delta = wheel.angleDelta.y + wheel.angleDelta.x
                const at = block.alongVertical ? viewport.contentY : viewport.contentX
                const max = block.alongVertical ? viewport.contentHeight - viewport.height
                    : viewport.contentWidth - viewport.width
                if (block.scrollable && max > 0 && (delta < 0 ? at < max : at > 0)) {
                    const next = Math.max(0, Math.min(max, at - delta))
                    if (block.alongVertical) viewport.contentY = next
                    else viewport.contentX = next
                    collected = 0
                } else {
                    collected += delta
                    while (Math.abs(collected) >= 120) {
                        tilegram.dispatch(collected < 0 ? "tray_scroll next" : "tray_scroll prev")
                        collected += collected < 0 ? 120 : -120
                    }
                }
            }
        }
    }
    ListView {
        id: list
        objectName: "trayBlockList"
        visible: block.useList
        x: block.padding
        y: block.padding + block.titleHeight
        width: Math.max(0, block.width - 2 * block.padding)
        height: Math.max(0, block.height - 2 * block.padding - block.titleHeight)
        model: block.useList ? tilegram.trayBlockModel(block.blockName) : null
        spacing: block.style.spacing
        boundsBehavior: Flickable.StopAtBounds
        interactive: false
        clip: true
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: tilegram.config.animation.duration_ms } }
        remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: tilegram.config.animation.duration_ms } }
        displaced: Transition { NumberAnimation { properties: "x,y"; duration: tilegram.config.animation.duration_ms; easing.type: Easing.BezierSpline; easing.bezierCurve: tilegram.config.animation.bezier.concat([1, 1]) } }
        delegate: TrayCell {
            width: block.sidebar ? ListView.view.width : implicitWidth
            x: block.sidebar || block.alignment === "start" ? 0
                : block.alignment === "end" ? ListView.view.width - width
                : (ListView.view.width - width) / 2
            vertical: block.vertical
            sidebar: block.sidebar
            style: block.style
            avatarSize: block.options.avatar_size === undefined
                ? tilegram.config.tray.avatar_size : block.options.avatar_size
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property real collected: 0
            onWheel: wheel => {
                const delta = wheel.angleDelta.y + wheel.angleDelta.x
                const max = Math.max(0, list.contentHeight - list.height)
                if (max > 0 && (delta < 0 ? list.contentY < max : list.contentY > 0)) {
                    list.contentY = Math.max(0, Math.min(max, list.contentY - delta))
                    collected = 0
                } else {
                    collected += delta
                    while (Math.abs(collected) >= 120) {
                        tilegram.dispatch(collected < 0 ? "tray_scroll next" : "tray_scroll prev")
                        collected += collected < 0 ? 120 : -120
                    }
                }
            }
        }
    }
    function revealSelection() {
        if (useList) {
            const index = tilegram.trayBlockSelectedIndex(blockName)
            if (index >= 0) list.positionViewAtIndex(index, ListView.Contain)
            return
        }
        for (let i = 0; i < grid.children.length; ++i) {
            const cell = grid.children[i]
            if (cell.item === undefined || !cell.item.selected) continue
            const p = cell.mapToItem(grid, 0, 0)
            if (alongVertical) {
                if (p.y < viewport.contentY) viewport.contentY = p.y
                else if (p.y + cell.height > viewport.contentY + viewport.height)
                    viewport.contentY = Math.max(0, p.y + cell.height - viewport.height)
            } else {
                if (p.x < viewport.contentX) viewport.contentX = p.x
                else if (p.x + cell.width > viewport.contentX + viewport.width)
                    viewport.contentX = Math.max(0, p.x + cell.width - viewport.width)
            }
        }
    }
    Connections {
        target: tilegram
        function onTrayChanged() { Qt.callLater(block.revealSelection) }
    }
}
