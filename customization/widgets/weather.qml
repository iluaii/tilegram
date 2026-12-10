// Weather now and for five days, open-meteo.com with no key. Settings in
// [widgets.weather]: city = "Kyiv" or latitude/longitude, fahrenheit,
// refresh_min. Makes no requests until a place is set.
import QtQuick
import Tilegram.Ui

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette

    implicitWidth: 320
    implicitHeight: 210
    color: filled ? colors.surface : "transparent"

    Weather {
        id: weather
        city: root.options.city || ""
        latitude: root.options.latitude === undefined ? NaN : root.options.latitude
        longitude: root.options.longitude === undefined ? NaN : root.options.longitude
        fahrenheit: !!root.options.fahrenheit
        refreshMinutes: root.options.refresh_min || 20
    }

    Text {
        anchors.centerIn: parent
        width: parent.width - 28
        visible: !weather.ready
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: !weather.configured
            ? "Set a city in the config:\n[widgets.weather]\ncity = \"London\""
            : weather.error || "Loading weather…"
        color: root.colors.text
        opacity: 0.7
        font.pixelSize: 12
    }

    Column {
        visible: weather.ready
        anchors.fill: parent
        anchors.margins: root.filled ? 14 : 0
        spacing: 12

        Row {
            spacing: 14
            Text {
                text: weather.icon
                color: root.colors.accent
                font.pixelSize: 44
                anchors.verticalCenter: parent.verticalCenter
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: Math.round(weather.temperature) + weather.unit
                    color: root.colors.text
                    font.pixelSize: 30
                    font.weight: Font.Light
                }
                Text {
                    text: weather.summary + " · " + weather.place
                    color: root.colors.text
                    opacity: 0.7
                    font.pixelSize: 12
                }
            }
        }

        Text {
            text: "Feels like " + Math.round(weather.feelsLike) + weather.unit
                + " · wind " + Math.round(weather.wind) + " km/h · humidity " + weather.humidity + "%"
            width: parent.width
            elide: Text.ElideRight
            color: root.colors.text
            opacity: 0.6
            font.pixelSize: 11
        }

        Row {
            spacing: 0
            width: parent.width
            Repeater {
                model: weather.days
                delegate: Column {
                    required property var modelData
                    width: parent.width / Math.max(1, weather.days.length)
                    spacing: 2
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: new Date(parent.modelData.date + "T12:00").toLocaleDateString(Qt.locale(), "ddd")
                        color: root.colors.text
                        opacity: 0.6
                        font.pixelSize: 11
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: weather.glyph(parent.modelData.code, true)
                        color: root.colors.accent
                        font.pixelSize: 18
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(parent.modelData.max) + "° " + Math.round(parent.modelData.min) + "°"
                        color: root.colors.text
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
