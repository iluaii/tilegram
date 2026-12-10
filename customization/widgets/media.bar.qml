// What's playing, in the tray: a note and the title. Empty without players.
// [widgets.media] bar_width — width of the title in the tray.
import QtQuick
import Tilegram

Row {
    id: bar

    property var options: ({})
    readonly property var colors: tilegram.config.palette

    spacing: 5

    Media {
        id: media
        player: bar.options.player || ""
    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: media.playing ? "♪" : "♫"
        color: media.playing ? bar.colors.accent : bar.colors.text
        opacity: media.available ? 1 : 0.4
        font.pixelSize: 13
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: media.available
        width: Math.min(implicitWidth, bar.options.bar_width || 140)
        textFormat: Text.PlainText
        text: media.title || media.identity
        color: bar.colors.text
        elide: Text.ElideRight
        font.pixelSize: 11
    }
}
