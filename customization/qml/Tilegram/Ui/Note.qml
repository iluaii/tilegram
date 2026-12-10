// A card shaped like a note: three rounded corners and one cut off at 45°
// (bottom right by default), with an accent stroke along the cut, like a
// folded corner. Background widgets and drawers use it with shape = "note".
import QtQuick

Canvas {
    id: note

    property color fill: "#cc131519"
    property color stroke: "transparent"
    property int strokeWidth: 0
    property color accent: "#7aa2f7"
    property real radius: 8
    property real cut: 14
    // The cut corner: top_left, top_right, bottom_left or bottom_right.
    property string corner: "bottom_right"

    antialiasing: true
    onFillChanged: requestPaint()
    onStrokeChanged: requestPaint()
    onAccentChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onCornerChanged: requestPaint()

    // The outline in local coordinates: corners clockwise from the top left,
    // each rounded with radius or, for the cut one, cut at 45°.
    function outline(ctx, inset) {
        const x0 = inset, y0 = inset
        const x1 = width - inset, y1 = height - inset
        const r = Math.max(0, Math.min(radius, (x1 - x0) / 2, (y1 - y0) / 2))
        const c = Math.max(0, Math.min(cut, (x1 - x0) / 2, (y1 - y0) / 2))
        // [corner x, corner y, name, direction in, direction out]
        const corners = [
            [x0, y0, "top_left", [0, 1], [1, 0]],
            [x1, y0, "top_right", [-1, 0], [0, 1]],
            [x1, y1, "bottom_right", [0, -1], [-1, 0]],
            [x0, y1, "bottom_left", [1, 0], [0, -1]]
        ]
        ctx.beginPath()
        for (let i = 0; i < 4; ++i) {
            const [x, y, name, din, dout] = corners[i]
            // Points where the straight edges meet the corner.
            const d = name === corner ? c : r
            const ax = x + din[0] * d, ay = y + din[1] * d
            const bx = x + dout[0] * d, by = y + dout[1] * d
            if (i === 0)
                ctx.moveTo(ax, ay)
            else
                ctx.lineTo(ax, ay)
            if (name === corner || d === 0)
                ctx.lineTo(bx, by)
            else
                ctx.arcTo(x, y, bx, by, d)
        }
        ctx.closePath()
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        outline(ctx, 0)
        ctx.fillStyle = fill
        ctx.fill()
        if (strokeWidth > 0) {
            outline(ctx, strokeWidth / 2)
            ctx.lineWidth = strokeWidth
            ctx.strokeStyle = stroke
            ctx.stroke()
        }
        // The fold: an accent stroke along the cut.
        const c = Math.max(0, Math.min(cut, width / 2, height / 2))
        if (c > 0) {
            const right = corner.endsWith("right")
            const bottom = corner.startsWith("bottom")
            const x = right ? width - 1 : 1
            const y = bottom ? height - 1 : 1
            const sx = right ? -1 : 1
            const sy = bottom ? -1 : 1
            ctx.beginPath()
            ctx.moveTo(x + sx * (c - 1), y)
            ctx.lineTo(x, y + sy * (c - 1))
            ctx.lineWidth = 2
            ctx.strokeStyle = accent
            ctx.lineCap = "round"
            ctx.stroke()
        }
    }
}
