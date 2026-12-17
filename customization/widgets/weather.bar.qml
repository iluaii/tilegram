// Weather in the tray: an icon and the temperature.
import QtQuick
import Tilegram.Ui

Flow {
    id: bar

    property var options: ({})
    // A tray on the left or right edge: the items stack across.
    property bool vertical: false
    readonly property var colors: tilegram.config.palette

    flow: bar.vertical ? Flow.TopToBottom : Flow.LeftToRight
    spacing: 4

    Weather {
        id: weather
        city: bar.options.city || ""
        latitude: bar.options.latitude === undefined ? NaN : bar.options.latitude
        longitude: bar.options.longitude === undefined ? NaN : bar.options.longitude
        fahrenheit: !!bar.options.fahrenheit
        refreshMinutes: bar.options.refresh_min || 20
    }

    Text {
        text: weather.ready ? weather.icon : "☁"
        color: bar.colors.accent
        opacity: weather.ready ? 1 : 0.5
        font.pixelSize: 13
    }
    Text {
        visible: weather.ready
        text: Math.round(weather.temperature) + "°"
        color: bar.colors.text
        font.pixelSize: 12
        font.features: { "tnum": 1 }
    }
}
