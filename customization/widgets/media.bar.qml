// What's playing, in the tray: a note and the title. Empty without players.
// [widgets.media] bar_width — width of the title in the tray.
import QtQuick
import Tilegram

Flow {
    id: bar

    property var options: ({})
    // A tray on the left or right edge: the items stack across.
    property bool vertical: false
    readonly property var colors: tilegram.config.palette

    flow: bar.vertical ? Flow.TopToBottom : Flow.LeftToRight
    spacing: 5

    Media {
        id: media
        player: bar.options.player || ""
    }

    Text {
        text: media.playing ? "♪" : "♫"
        color: media.playing ? bar.colors.accent : bar.colors.text
        opacity: media.available ? 1 : 0.4
        font.pixelSize: 13
    }
    Text {
        // A vertical tray keeps the note only: the drawer has the title.
        visible: media.available && !bar.vertical
        width: Math.min(implicitWidth, bar.options.bar_width || 140)
        textFormat: Text.PlainText
        text: media.title || media.identity
        color: bar.colors.text
        elide: Text.ElideRight
        font.pixelSize: 11
    }
}
