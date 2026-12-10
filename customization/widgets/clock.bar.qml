// Clock in the tray. Hover to slide out the calendar.
// [widgets.clock] bar_format — time format in the tray.
import QtQuick

Text {
    property date now: new Date()
    property var options: ({})

    text: Qt.formatTime(now, options.bar_format || "HH:mm")
    color: tilegram.config.palette.text
    font.pixelSize: 13
    font.weight: Font.DemiBold
    font.features: { "tnum": 1 }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: parent.now = new Date()
    }
}
