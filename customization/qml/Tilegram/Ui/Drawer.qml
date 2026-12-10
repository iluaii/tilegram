// A tray drawer in the spirit of caelestia: slides out from under the tray in
// its color and is rounded inward where they meet, as if it grows out of it.
// Inside is a widget from widgets/<name>.qml. The size comes from
// [widgets.<name>] width/height or the widget's implicitWidth/implicitHeight,
// the behavior from [drawer].
import QtQuick
import Tilegram

Overlay {
    id: drawer

    readonly property var settings: tilegram.config.drawer
    readonly property var style: tilegram.config.tray.style
    readonly property string edge: tilegram.config.tray.edge
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property string animation: settings.animation
    // note: a separate card under the tray with a cut corner, not grown out of it.
    readonly property bool note: settings.shape === "note"
    readonly property int gap: note ? 6 : 0
    readonly property int cut: 16
    readonly property int ear: settings.ears && !note ? Math.max(6, Math.min(14, style.radius + 4)) : 0
    readonly property int radius: Math.max(8, style.radius + 4)
    readonly property int pad: settings.padding
    readonly property var bezier: tilegram.config.animation.bezier.concat([1, 1])
    readonly property int duration: Math.max(180, tilegram.config.animation.duration_ms * 2.4)

    // The widget on screen; when closing it stays until the drawer is gone.
    property string current: ""
    property real progress: Drawers.name !== "" ? 1 : 0
    readonly property var options: (tilegram.config.widgets || {})[current] || ({})

    readonly property real contentWidth: options.width
        || (loader.item ? (loader.item.implicitWidth || 320) : 320)
    readonly property real contentHeight: options.height
        || (loader.item ? (loader.item.implicitHeight || 320) : 320)
    readonly property rect cell: Drawers.cell
    readonly property rect trayRect: Drawers.tray
    // Depth of the drawer from the tray's edge.
    readonly property real depth: vertical ? width : height

    width: contentWidth + 2 * pad + (vertical ? 0 : 2 * ear)
    height: contentHeight + 2 * pad + (vertical ? 2 * ear : 0)
    // Along the edge: opposite the cell, but so the "ears" rest on the
    // flat part of the tray. If the drawer is wider than the tray — centered on it.
    readonly property real trayRadius: style.radius
    readonly property real alongSize: vertical ? height : width
    readonly property real trayStart: vertical ? trayRect.y : trayRect.x
    readonly property real trayLength: vertical ? trayRect.height : trayRect.width
    readonly property real windowLength: !parent ? 0 : vertical ? parent.height : parent.width
    readonly property real wanted: (vertical ? cell.y + cell.height / 2 : cell.x + cell.width / 2) - alongSize / 2
    readonly property real low: trayStart + trayRadius
    readonly property real high: trayStart + trayLength - trayRadius - alongSize
    readonly property real along: Math.max(0, Math.min(windowLength - alongSize, low <= high
        ? Math.max(low, Math.min(high, wanted))
        : trayStart + (trayLength - alongSize) / 2))
    // Which ends of the drawer lie under the tray: "ears" there, a normal corner otherwise.
    readonly property bool attachStart: !note && along >= trayStart + trayRadius - 1
    readonly property bool attachEnd: !note && along + alongSize <= trayStart + trayLength - trayRadius + 1

    x: !parent ? 0
        : edge === "left" ? trayRect.x + trayRect.width + gap
        : edge === "right" ? trayRect.x - width - gap
        : along
    y: !parent ? 0
        : edge === "top" ? trayRect.y + trayRect.height + gap
        : edge === "bottom" ? trayRect.y - height - gap
        : along
    visible: current !== "" && progress > 0

    Behavior on progress {
        NumberAnimation {
            duration: drawer.animation === "fade" ? drawer.duration * 0.7 : drawer.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: drawer.bezier
        }
    }
    Behavior on x {
        enabled: drawer.visible && !drawer.vertical
        NumberAnimation { duration: drawer.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: drawer.bezier }
    }
    Behavior on y {
        enabled: drawer.visible && drawer.vertical
        NumberAnimation { duration: drawer.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: drawer.bezier }
    }

    Connections {
        target: tilegram
        function onDrawerRequested(name) { Drawers.request(name) }
    }

    Connections {
        target: Drawers
        function onNameChanged() {
            if (Drawers.name !== "")
                drawer.current = Drawers.name
            else if (overlayFocus.activeFocus)
                tilegram.releaseFocus()
        }
    }
    onProgressChanged: {
        if (progress === 0 && Drawers.name === "")
            current = ""
        else if (progress === 1)
            under.refresh()
    }
    onCurrentChanged: if (progress === 1) under.refresh()

    // Hovering a cell opens the drawer after open_delay_ms.
    Timer {
        interval: Math.max(1, drawer.settings.open_delay_ms)
        running: Drawers.wanted !== "" && Drawers.cellHovered
            && Drawers.name !== Drawers.wanted
        onTriggered: Drawers.show(Drawers.wanted)
    }

    // The mouse left both the cell and the drawer — close after a delay so
    // the cursor can travel from the tray to the drawer.
    Timer {
        interval: Math.max(1, drawer.settings.close_delay_ms)
        running: Drawers.name !== "" && !Drawers.pinned
            && !Drawers.cellHovered && !Drawers.drawerHovered
        onTriggered: Drawers.close()
    }

    HoverHandler {
        onHoveredChanged: Drawers.drawerHovered = hovered
    }

    FocusScope {
        id: overlayFocus
        anchors.fill: parent
        Keys.onEscapePressed: Drawers.close()

        // The visible part: with grow it grows from the tray's edge, otherwise the whole drawer.
        Item {
            id: reveal
            readonly property real shown: drawer.animation === "grow" ? drawer.progress : 1
            clip: true
            x: drawer.edge === "right" ? drawer.width * (1 - shown) : 0
            y: drawer.edge === "bottom" ? drawer.height * (1 - shown) : 0
            width: drawer.vertical ? drawer.width * shown : drawer.width
            height: drawer.vertical ? drawer.height : drawer.height * shown

            Item {
                id: sheet
                width: drawer.width
                height: drawer.height
                // slide — slides out from under the tray; grow and fade stay in place.
                readonly property real hidden: drawer.animation === "slide" ? 1 - drawer.progress : 0
                // A note is a card of its own: a short slide and a fade instead
                // of coming out from under the tray across the gap.
                readonly property real travel: drawer.note ? 12 : (drawer.vertical ? width : height)
                x: -reveal.x + (drawer.edge === "left" ? -hidden * travel
                    : drawer.edge === "right" ? hidden * travel : 0)
                y: -reveal.y + (drawer.edge === "top" ? -hidden * travel
                    : drawer.edge === "bottom" ? hidden * travel : 0)
                opacity: drawer.animation === "fade" || drawer.note ? drawer.progress : 1

                // Glass: what's under the drawer, blurred. Without it chats and the
                // background read through the drawer on a translucent tray.
                Backdrop {
                    id: under
                    x: drawer.vertical ? 0 : drawer.ear
                    y: drawer.vertical ? drawer.ear : 0
                    width: parent.width - (drawer.vertical ? 0 : 2 * drawer.ear)
                    height: parent.height - (drawer.vertical ? 2 * drawer.ear : 0)
                    radius: drawer.radius
                    blur: 36
                    visible: drawer.settings.blur && shape.fill.a < 0.999
                }

                Canvas {
                    id: shape
                    anchors.fill: parent
                    antialiasing: true
                    readonly property color fill: drawer.style.fill
                    readonly property color stroke: drawer.style.border
                    readonly property int strokeWidth: drawer.style.border_width
                    onFillChanged: requestPaint()
                    onStrokeChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Connections {
                        target: drawer
                        function onEdgeChanged() { shape.requestPaint() }
                        function onEarChanged() { shape.requestPaint() }
                        function onAttachStartChanged() { shape.requestPaint() }
                        function onAttachEndChanged() { shape.requestPaint() }
                        function onNoteChanged() { shape.requestPaint() }
                    }

                    // The path is built for a tray at the top (u along the edge, v inward)
                    // and rotated to the real edge.
                    function outline(ctx) {
                        const W = width, H = height
                        const U = drawer.vertical ? H : W
                        const V = drawer.vertical ? W : H
                        const e = Math.min(drawer.ear, V / 2)
                        const R = Math.min(drawer.radius, (U - 2 * e) / 2, V - e)
                        if (drawer.edge === "bottom")
                            ctx.setTransform(1, 0, 0, -1, 0, H)
                        else if (drawer.edge === "left")
                            ctx.setTransform(0, 1, 1, 0, 0, 0)
                        else if (drawer.edge === "right")
                            ctx.setTransform(0, 1, -1, 0, W, 0)
                        // An end not under the tray: a normal rounded corner.
                        const T = Math.min(R, V / 2)
                        ctx.beginPath()
                        if (drawer.note) {
                            // Rounded corners, the far end's outer corner cut off.
                            const c = Math.min(drawer.cut, U / 2, V / 2)
                            ctx.moveTo(T, 0)
                            ctx.lineTo(U - T, 0)
                            ctx.arcTo(U, 0, U, T, T)
                            ctx.lineTo(U, V - c)
                            ctx.lineTo(U - c, V)
                            ctx.lineTo(R, V)
                            ctx.arcTo(0, V, 0, V - R, R)
                            ctx.lineTo(0, T)
                            ctx.arcTo(0, 0, T, 0, T)
                            return
                        }
                        if (drawer.attachStart) {
                            ctx.moveTo(0, 0)
                            if (e > 0)
                                ctx.arc(0, e, e, -Math.PI / 2, 0, false)
                        } else {
                            ctx.moveTo(e + T, 0)
                            ctx.arcTo(e, 0, e, T, T)
                        }
                        ctx.lineTo(e, V - R)
                        ctx.arcTo(e, V, e + R, V, R)
                        ctx.lineTo(U - e - R, V)
                        ctx.arcTo(U - e, V, U - e, V - R, R)
                        if (drawer.attachEnd) {
                            ctx.lineTo(U - e, e)
                            if (e > 0)
                                ctx.arc(U, e, e, Math.PI, Math.PI * 1.5, false)
                        } else {
                            ctx.lineTo(U - e, T)
                            ctx.arcTo(U - e, 0, U - e - T, 0, T)
                        }
                    }

                    function draw(ctx, color, border) {
                        ctx.reset()
                        outline(ctx)
                        ctx.closePath()
                        ctx.fillStyle = color
                        ctx.fill()
                        if (border && strokeWidth > 0) {
                            // Outline without the side that meets the tray.
                            outline(ctx)
                            if (drawer.note)
                                ctx.closePath()
                            ctx.lineWidth = strokeWidth
                            ctx.strokeStyle = stroke
                            ctx.stroke()
                        }
                        if (drawer.note) {
                            // The fold: an accent stroke along the cut.
                            const U = drawer.vertical ? height : width
                            const V = drawer.vertical ? width : height
                            const c = Math.min(drawer.cut, U / 2, V / 2)
                            ctx.beginPath()
                            ctx.moveTo(U - c, V - 1)
                            ctx.lineTo(U - 1, V - c)
                            ctx.lineWidth = 2
                            ctx.lineCap = "round"
                            ctx.strokeStyle = tilegram.config.palette.accent
                            ctx.stroke()
                        }
                    }

                    onPaint: draw(getContext("2d"), fill, true)
                }

                Loader {
                    id: loader
                    x: drawer.pad + (drawer.vertical ? 0 : drawer.ear)
                    y: drawer.pad + (drawer.vertical ? drawer.ear : 0)
                    width: drawer.contentWidth
                    height: drawer.contentHeight
                    opacity: drawer.progress
                    source: drawer.current !== "" ? tilegram.widgetUrl(drawer.current, "") : ""
                    onLoaded: {
                        if ("filled" in item)
                            item.filled = false
                        if ("options" in item)
                            item.options = Qt.binding(() => drawer.options)
                    }
                }

                Text {
                    anchors.centerIn: loader
                    visible: drawer.current !== "" && loader.status !== Loader.Ready
                    width: loader.width
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    text: loader.status === Loader.Error
                        ? "Error in widget \"" + drawer.current + "\", see the Tilegram output"
                        : "No widget \"" + drawer.current + "\""
                    color: tilegram.config.palette.text
                    font.pixelSize: 12
                }
            }
        }
    }
}
