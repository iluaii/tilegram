// The tray along a window edge, per [tray].
import QtQuick
import QtQuick.Layouts

Item {
    id: tray
    objectName: "tray"

    property string edge: "top"
    // A shell may host the tray in a separate overlay while keeping its
    // layout relative to the window.
    property Item layoutParent: parent
    property bool overlayHosted: false
    readonly property var config: tilegram.config.tray
    readonly property var style: config.style
    readonly property var blockOrder: {
        const layout = config.layout || ({})
        const start = layout.start || [], center = layout.center || [], end = layout.end || []
        if (start.length + center.length + end.length === 0) return []
        const names = start.concat([""], center, center.length ? [""] : [], end)
        return names
    }
    readonly property bool modular: blockOrder.length > 0
    readonly property bool blockStretches: blockOrder.some(name => name !== "" && !!config.blocks[name].stretch)
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool compact: config.compact
    readonly property bool sidebar: vertical && config.sidebar
    property real resizeWidth: -1
    readonly property bool resizing: resizeHandle.pressed
    // islands: groups of items between gap items get backgrounds of their
    // own, like fwm's tray; the tray itself stays transparent.
    readonly property bool islands: style.islands
    // A gap around the background while the tray floats free of the edge.
    readonly property int inset: compact || islands ? style.inset : 0
    // Space between the tray's edge and its first and last item.
    readonly property int padding: style.padding
    // Space between two islands.
    readonly property int islandGap: style.island_gap
    // Where the items sit along the edge: start, center or end.
    readonly property bool alignStart: config.align === "start"
    readonly property bool alignEnd: config.align === "end"
    // Thickness across the edge. Items that need more room across the tray
    // make it thicker: they never spill out of it.
    readonly property int thickness: sidebar ? Math.max(80, resizeWidth >= 0 ? resizeWidth : style.size)
        : Math.max(style.size, (vertical ? (modular ? blocksLayout.implicitWidth : content.implicitWidth) : (modular ? blocksLayout.implicitHeight : content.implicitHeight)) + 2 * inset)
    property var islandRects: []
    readonly property int duration: tilegram.config.animation.duration_ms
    readonly property var bezier: tilegram.config.animation.bezier.concat([1, 1])
    readonly property real available: vertical ? layoutParent.height : layoutParent.width
    // The length the items need, with the padding and the gap around them.
    readonly property real wanted: (vertical
        ? (modular ? blocksLayout.implicitHeight : content.implicitHeight)
        : (modular ? blocksLayout.implicitWidth : content.implicitWidth)) + 2 * (padding + inset)
    readonly property real length: compact ? Math.min(available, wanted) : available

    width: vertical ? thickness : length
    height: vertical ? length : thickness
    x: overlayHosted ? 0 : edge === "right" ? parent.width - width
        : vertical ? 0
        : alignStart ? 0
        : alignEnd ? parent.width - width
        : Math.round((parent.width - width) / 2)
    y: overlayHosted ? 0 : edge === "bottom" ? parent.height - height
        : !vertical ? 0
        : alignStart ? 0
        : alignEnd ? parent.height - height
        : Math.round((parent.height - height) / 2)

    Behavior on width {
        enabled: !tray.vertical
        NumberAnimation { duration: tray.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: tray.bezier }
    }
    Behavior on height {
        enabled: tray.vertical
        NumberAnimation { duration: tray.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: tray.bezier }
    }

    // Drawers dock to the tray's background.
    Component.onCompleted: {
        Drawers.trayItem = background
        Qt.callLater(placeIslands)
    }
    onIslandsChanged: Qt.callLater(placeIslands)
    onWidthChanged: Qt.callLater(placeIslands)
    onHeightChanged: Qt.callLater(placeIslands)

    // The selected item stays in view when the catch zone moves.
    Connections {
        target: tilegram
        function onTrayChanged() { Qt.callLater(tray.revealSelection) }
    }

    // Backgrounds of the islands: one for each run of items between gaps.
    function placeIslands() {
        if (!tray.islands || tray.modular) {
            islandRects = []
            return
        }
        const cells = []
        for (let i = 0; i < content.children.length; ++i) {
            const child = content.children[i]
            if (child.kind !== undefined && child.visible)
                cells.push(child)
        }
        // Repeater order is the configured order, including island separators.
        const result = []
        let from = -1, to = -1
        const flush = () => {
            if (from < 0)
                return
            // The background clips what is scrolled out of the tray.
            const start = from - tray.padding, end = to + tray.padding
            result.push(tray.vertical
                ? { x: 0, y: start, w: background.width, h: end - start }
                : { x: start, y: 0, w: end - start, h: background.height })
            from = to = -1
        }
        for (const cell of cells) {
            if (cell.kind === "gap") {
                flush()
                continue
            }
            const size = tray.vertical ? cell.height : cell.width
            if (size <= 0)
                continue
            // Where the item is now: laid out, aligned and scrolled.
            const point = cell.mapToItem(background, 0, 0)
            const at = tray.vertical ? point.y : point.x
            if (from < 0)
                from = at
            from = Math.min(from, at)
            to = Math.max(to, at + size)
        }
        flush()
        islandRects = result
    }

    // Scroll the tray so the selected chat or folder is seen.
    function revealSelection() {
        let selected = null
        for (let i = 0; i < content.children.length; ++i) {
            const cell = content.children[i]
            if (cell.item !== undefined && cell.item.selected)
                selected = cell
        }
        if (!selected)
            return
        const point = selected.mapToItem(content, 0, 0)
        const low = tray.vertical ? point.y : point.x
        const high = tray.vertical ? point.y + selected.height : point.x + selected.width
        const view = tray.vertical ? viewport.contentY : viewport.contentX
        const extent = tray.vertical ? viewport.height : viewport.width
        const total = tray.vertical ? viewport.contentHeight : viewport.contentWidth
        if (low < view) {
            if (tray.vertical) viewport.contentY = low
            else viewport.contentX = low
        } else if (high > view + extent) {
            const next = Math.min(high - extent, Math.max(0, total - extent))
            if (tray.vertical) viewport.contentY = next
            else viewport.contentX = next
        }
    }

    Rectangle {
        id: background
        anchors.fill: parent
        anchors.margins: tray.inset
        color: tray.islands ? "transparent" : tray.style.fill
        radius: tray.style.radius
        border.width: tray.islands ? 0
            : tilegram.pendingOpen !== "" ? Math.max(1, tray.style.border_width) : tray.style.border_width
        border.color: tilegram.pendingOpen !== "" ? tilegram.config.palette.accent : tray.style.border
        clip: true

        // Backgrounds of the islands, under the items.
        Repeater {
            model: tray.islandRects
            delegate: Rectangle {
                required property var modelData
                x: modelData.x
                y: modelData.y
                width: modelData.w
                height: modelData.h
                color: tray.style.fill
                radius: Math.min(tray.style.radius, Math.min(width, height) / 2)
                border.width: tilegram.pendingOpen !== "" ? Math.max(1, tray.style.border_width) : tray.style.border_width
                border.color: tilegram.pendingOpen !== "" ? tilegram.config.palette.accent : tray.style.border
            }
        }

        // The items. When they don't fit, they scroll inside the tray.
        Flickable {
            id: viewport
            visible: !tray.modular
            anchors.fill: parent
            anchors.leftMargin: tray.vertical ? 0 : tray.padding
            anchors.rightMargin: tray.vertical ? 0 : tray.padding
            anchors.topMargin: tray.vertical ? tray.padding : 0
            anchors.bottomMargin: tray.vertical ? tray.padding : 0
            contentWidth: tray.vertical ? width : content.x + content.width
            contentHeight: tray.vertical ? content.y + content.height : height
            flickableDirection: tray.vertical ? Flickable.VerticalFlick : Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            // The wheel scrolls it; a press belongs to the items, not a drag.
            interactive: false
            clip: true
            onContentXChanged: Qt.callLater(tray.placeIslands)
            onContentYChanged: Qt.callLater(tray.placeIslands)

            GridLayout {
                id: content
                objectName: "trayContent"
                // Along the tray the items fill it; across it they keep
                // their size and sit centered.
                width: tray.vertical ? (tray.sidebar ? viewport.width : Math.max(implicitWidth, viewport.width)) : implicitWidth
                height: tray.vertical ? implicitHeight : Math.max(implicitHeight, viewport.height)
                x: tray.vertical ? Math.round((viewport.width - width) / 2)
                    : width >= viewport.width ? 0
                    : tray.alignStart ? 0
                    : tray.alignEnd ? viewport.width - width
                    : Math.round((viewport.width - width) / 2)
                y: tray.vertical
                    ? height >= viewport.height ? 0
                    : tray.alignStart ? 0
                    : tray.alignEnd ? viewport.height - height
                    : Math.round((viewport.height - height) / 2)
                    : 0
                flow: tray.vertical ? GridLayout.LeftToRight : GridLayout.TopToBottom
                rows: tray.vertical ? -1 : config.lanes
                columns: tray.vertical ? config.lanes : -1
                rowSpacing: tray.style.spacing
                columnSpacing: tray.style.spacing
                onXChanged: Qt.callLater(tray.placeIslands)
                onYChanged: Qt.callLater(tray.placeIslands)
                onImplicitWidthChanged: Qt.callLater(tray.placeIslands)
                onImplicitHeightChanged: Qt.callLater(tray.placeIslands)

                Repeater {
                    model: tray.modular ? null : tilegram.trayModel
                    delegate: TrayCell {
                        vertical: tray.vertical
                        stretch: tray.sidebar || !tray.compact || tray.style.stretch_items
                        sidebar: tray.sidebar
                        Layout.minimumWidth: tray.sidebar ? 0 : implicitWidth
                        Layout.columnSpan: tray.vertical && kind === "gap" ? tray.config.lanes : 1
                        Layout.rowSpan: !tray.vertical && kind === "gap" ? tray.config.lanes : 1
                        gapSize: Math.max(0, tray.islandGap + 2 * tray.padding - 2 * tray.style.spacing)
                        onXChanged: Qt.callLater(tray.placeIslands)
                        onYChanged: Qt.callLater(tray.placeIslands)
                        onWidthChanged: Qt.callLater(tray.placeIslands)
                        onHeightChanged: Qt.callLater(tray.placeIslands)
                        onVisibleChanged: Qt.callLater(tray.placeIslands)
                    }
                }
            }
        }

        GridLayout {
            id: blocksLayout
            visible: tray.modular
            anchors.fill: parent
            anchors.margins: tray.padding
            flow: tray.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            columns: tray.vertical ? 1 : -1
            rows: tray.vertical ? -1 : 1
            rowSpacing: tray.style.spacing
            columnSpacing: tray.style.spacing
            Repeater {
                model: tray.blockOrder
                delegate: Loader {
                    required property string modelData
                    readonly property bool spacer: modelData === ""
                    readonly property var opts: spacer ? ({}) : tray.config.blocks[modelData]
                    sourceComponent: spacer ? null : blockComponent
                    Layout.fillWidth: tray.vertical ? (spacer || opts.width === undefined) : (spacer ? !tray.blockStretches : !!opts.stretch)
                    Layout.fillHeight: !tray.vertical ? (spacer || opts.height === undefined) : (spacer ? !tray.blockStretches : !!opts.stretch)
                    Layout.minimumWidth: spacer ? 0 : tray.vertical
                        ? Math.min(opts.min_width ?? 0, Math.max(0, blocksLayout.width - 2 * (opts.margin || 0)))
                        : (opts.min_width ?? (opts.stretch ? 0 : Math.min(implicitWidth, opts.max_width ?? Infinity)))
                    Layout.minimumHeight: spacer ? 0 : !tray.vertical
                        ? Math.min(opts.min_height ?? 0, Math.max(0, blocksLayout.height - 2 * (opts.margin || 0)))
                        : (opts.min_height ?? (opts.stretch ? 0 : Math.min(implicitHeight, opts.max_height ?? Infinity)))
                    Layout.maximumWidth: spacer ? Infinity : (opts.max_width ?? Infinity)
                    Layout.maximumHeight: spacer ? Infinity : (opts.max_height ?? Infinity)
                    Layout.preferredWidth: spacer ? 0 : (opts.width ?? implicitWidth)
                    Layout.preferredHeight: spacer ? 0 : (opts.height ?? implicitHeight)
                    Layout.margins: spacer ? 0 : (opts.margin || 0)
                    Component {
                        id: blockComponent
                        TrayBlock {
                            blockName: modelData
                            options: opts
                            vertical: tray.vertical
                            sidebar: tray.sidebar
                        }
                    }
                }
            }
        }

        // The wheel scrolls the items that don't fit, then moves the catch
        // zone ($mod+1…0) along the list.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            property real collected: 0
            enabled: !tray.modular
            onWheel: wheel => {
                const delta = wheel.angleDelta.y + wheel.angleDelta.x
                const at = tray.vertical ? viewport.contentY : viewport.contentX
                const max = tray.vertical
                    ? viewport.contentHeight - viewport.height
                    : viewport.contentWidth - viewport.width
                if (max > 0 && (delta < 0 ? at < max : at > 0)) {
                    const next = Math.max(0, Math.min(max, at - delta))
                    if (tray.vertical)
                        viewport.contentY = next
                    else
                        viewport.contentX = next
                    collected = 0
                    return
                }
                collected += delta
                while (Math.abs(collected) >= 120) {
                    tilegram.dispatch(collected < 0 ? "tray_scroll next" : "tray_scroll prev")
                    collected += collected < 0 ? 120 : -120
                }
            }
        }
    }

    Rectangle {
        visible: tilegram.pendingOpen !== ""
        x: tray.vertical ? (tray.width - width) / 2 : background.x + background.width + 6
        y: tray.vertical ? background.y + background.height + 6 : (tray.height - height) / 2
        width: hint.implicitWidth + 14
        height: hint.implicitHeight + 8
        radius: Math.min(tray.style.badge_radius, height / 2)
        color: tilegram.config.palette.accent

        Text {
            id: hint
            anchors.centerIn: parent
            text: tilegram.pendingOpen === "split" ? "⊞ split" : "⇄ replace"
            color: "#1b1a18"
            font.family: tray.style.font !== "" ? tray.style.font : Qt.application.font.family
            font.pixelSize: tray.style.font_size - 1
        }
    }
    MouseArea {
        id: resizeHandle
        objectName: "trayResizeHandle"
        enabled: tray.sidebar && tray.config.resizable
        visible: enabled
        z: 10
        x: tray.edge === "right" ? 0 : tray.width - width
        width: 7
        height: parent.height
        cursorShape: Qt.SizeHorCursor
        property real startX: 0
        property real startWidth: 0
        onPressed: mouse => {
            startX = mapToGlobal(mouse.x, mouse.y).x
            startWidth = tray.thickness
        }
        onPositionChanged: mouse => {
            if (!pressed) return
            const delta = mapToGlobal(mouse.x, mouse.y).x - startX
            tray.resizeWidth = Math.round(Math.max(80, Math.min(400,
                Math.min(tray.layoutParent.width, startWidth + (tray.edge === "left" ? delta : -delta)))))
        }
        onReleased: {
            if (tray.resizeWidth >= 0) tilegram.saveTrayWidth(tray.resizeWidth)
            tray.resizeWidth = -1
        }
        onCanceled: tray.resizeWidth = -1
    }

}
