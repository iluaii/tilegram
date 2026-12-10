// The tray along a window edge, per [tray].
import QtQuick
import QtQuick.Layouts

Item {
    id: tray

    property string edge: "top"
    readonly property var config: tilegram.config.tray
    readonly property var style: config.style
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool compact: config.compact
    readonly property int thickness: style.size
    // islands: groups of items between gap items get backgrounds of their
    // own, like fwm's tray; the tray itself stays transparent.
    readonly property bool islands: style.islands
    readonly property int inset: compact || islands ? 4 : 0
    readonly property int padding: Math.max(6, Math.min(style.radius, 14))
    // Space between two islands.
    readonly property int islandGap: 8
    property var islandRects: []
    readonly property int duration: tilegram.config.animation.duration_ms
    readonly property var bezier: tilegram.config.animation.bezier.concat([1, 1])
    readonly property real available: vertical ? parent.height : parent.width
    readonly property real length: compact
        ? Math.min(available, (vertical ? content.implicitHeight : content.implicitWidth)
            + 2 * (padding + inset))
        : available

    width: vertical ? thickness : length
    height: vertical ? length : thickness
    x: edge === "right" ? parent.width - width : vertical ? 0 : Math.round((parent.width - width) / 2)
    y: edge === "bottom" ? parent.height - height : vertical ? Math.round((parent.height - height) / 2) : 0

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

    // Backgrounds of the islands: one for each run of items between gaps.
    function placeIslands() {
        if (!tray.islands) {
            islandRects = []
            return
        }
        const cells = []
        for (let i = 0; i < content.children.length; ++i) {
            const child = content.children[i]
            if (child.kind !== undefined && child.visible)
                cells.push(child)
        }
        cells.sort((a, b) => tray.vertical ? a.y - b.y : a.x - b.x)
        const result = []
        let from = -1, to = -1
        const flush = () => {
            if (from < 0)
                return
            const start = from - tray.padding, end = to + tray.padding
            result.push(tray.vertical
                ? { x: 0, y: content.y + start, w: background.width, h: end - start }
                : { x: content.x + start, y: 0, w: end - start, h: background.height })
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
            const a = tray.vertical ? cell.y : cell.x
            if (from < 0)
                from = a
            to = a + size
        }
        flush()
        islandRects = result
    }

    Repeater {
        model: tray.islandRects
        delegate: Rectangle {
            required property var modelData
            x: background.x + modelData.x
            y: background.y + modelData.y
            width: modelData.w
            height: modelData.h
            color: tray.style.fill
            radius: Math.min(tray.style.radius, Math.min(width, height) / 2)
            border.width: tilegram.pendingOpen !== "" ? Math.max(1, tray.style.border_width) : tray.style.border_width
            border.color: tilegram.pendingOpen !== "" ? tilegram.config.palette.accent : tray.style.border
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
        clip: !tray.islands

        // The wheel moves the catch zone ($mod+1…0) along the list.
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

        GridLayout {
            id: content
            x: tray.vertical && tray.compact ? Math.round((parent.width - width) / 2) : tray.padding
            y: tray.vertical ? tray.padding : Math.round((parent.height - height) / 2)
            width: tray.vertical && tray.compact ? implicitWidth : parent.width - 2 * tray.padding
            height: tray.vertical ? parent.height - 2 * tray.padding : implicitHeight
            flow: tray.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rows: tray.vertical ? -1 : 1
            columns: tray.vertical ? 1 : -1
            rowSpacing: tray.style.spacing
            columnSpacing: tray.style.spacing

            Repeater {
                model: tilegram.trayModel
                delegate: TrayCell {
                    vertical: tray.vertical
                    stretch: !tray.compact
                    gapSize: tray.islandGap + 2 * tray.padding - 2 * tray.style.spacing
                    onXChanged: Qt.callLater(tray.placeIslands)
                    onYChanged: Qt.callLater(tray.placeIslands)
                    onWidthChanged: Qt.callLater(tray.placeIslands)
                    onHeightChanged: Qt.callLater(tray.placeIslands)
                    onVisibleChanged: Qt.callLater(tray.placeIslands)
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
}
