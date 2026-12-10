// Flat one-color icons, like in fwm's menu: shapes on a 14×14 pixel
// grid, no fonts or emoji.
// name: folders, chats, settings, list, theme.
import QtQuick

Canvas {
    id: icon

    property string name
    property color color: "white"
    property real size: 14

    implicitWidth: Math.round(size)
    implicitHeight: Math.round(size)
    antialiasing: true

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onSizeChanged: requestPaint()

    function roundedRect(ctx, x, y, w, h, r) {
        ctx.moveTo(x + r, y)
        ctx.lineTo(x + w - r, y)
        ctx.arcTo(x + w, y, x + w, y + r, r)
        ctx.lineTo(x + w, y + h - r)
        ctx.arcTo(x + w, y + h, x + w - r, y + h, r)
        ctx.lineTo(x + r, y + h)
        ctx.arcTo(x, y + h, x, y + h - r, r)
        ctx.lineTo(x, y + r)
        ctx.arcTo(x, y, x + r, y, r)
    }

    // Icons are drawn on a 14×14 grid and hit whole pixels: lines and
    // edges sit on integer coordinates, otherwise at small sizes they
    // smear over two rows.
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const k = Math.min(width, height) / 14
        const p = v => Math.round(v * k)
        ctx.translate(Math.round((width - 14 * k) / 2), Math.round((height - 14 * k) / 2))
        ctx.fillStyle = icon.color
        ctx.beginPath()
        if (name === "folders") {
            // A folder: a tab at the top left, the body under it.
            ctx.moveTo(p(1), p(2))
            ctx.lineTo(p(5), p(2))
            ctx.lineTo(p(7), p(4))
            ctx.lineTo(p(13), p(4))
            ctx.lineTo(p(13), p(5))
            ctx.lineTo(p(1), p(5))
            ctx.closePath()
            roundedRect(ctx, p(1), p(6), p(12), p(6), p(1.5))
            ctx.fill()
        } else if (name === "chats") {
            // A speech bubble with a tail at the bottom left and three dots.
            roundedRect(ctx, p(1), p(2), p(12), p(8), p(2.5))
            ctx.moveTo(p(3), p(10))
            ctx.lineTo(p(3), p(13))
            ctx.lineTo(p(6), p(10))
            ctx.closePath()
            ctx.fill()
            ctx.globalCompositeOperation = "destination-out"
            for (const x of [3, 6, 9]) {
                ctx.fillRect(p(x), p(5), p(2), p(2))
            }
        } else if (name === "settings") {
            // Two sliders: 2-pixel tracks and knobs at different places.
            // A pixel of gap around each knob so it doesn't merge with the track.
            ctx.fillRect(p(1), p(3), p(12), p(2))
            ctx.fillRect(p(1), p(9), p(12), p(2))
            ctx.clearRect(p(2), p(1), p(6), p(6))
            ctx.clearRect(p(6), p(7), p(6), p(6))
            roundedRect(ctx, p(3), p(2), p(4), p(4), p(1.5))
            roundedRect(ctx, p(7), p(8), p(4), p(4), p(1.5))
            ctx.fill()
        } else if (name === "list") {
            // The chat list: three rows, each a dot and a line.
            for (const y of [2, 6, 10]) {
                roundedRect(ctx, p(1), p(y), p(2), p(2), p(1))
                ctx.fillRect(p(5), p(y), p(8), p(2))
            }
            ctx.fill()
        } else if (name === "theme") {
            // A palette: a round board with a notch, three paint holes.
            ctx.arc(p(7), p(7), p(6), 0, Math.PI * 2, false)
            ctx.fill()
            ctx.globalCompositeOperation = "destination-out"
            ctx.beginPath()
            ctx.arc(p(9.5), p(9.5), p(1.8), 0, Math.PI * 2, false)
            ctx.fill()
            for (const [x, y] of [[4.5, 6], [7, 3.8], [9.8, 5.2]]) {
                ctx.beginPath()
                ctx.arc(p(x), p(y), p(1.1), 0, Math.PI * 2, false)
                ctx.fill()
            }
        }
    }
}
