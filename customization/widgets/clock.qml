// Clock and a month calendar. Opens with the `widget clock` command.
// The mouse wheel over the calendar flips months, a click on the title — today.
// Settings in [widgets.clock]: time_format, date_format, calendar,
// week_start (1 — Monday, 0 — Sunday).
import QtQuick

Rectangle {
    id: root

    // false — no card of its own: on the background and in a tray drawer.
    property bool filled: true
    property var options: ({})
    readonly property string timeFormat: options.time_format || "HH:mm"
    readonly property string dateFormat: options.date_format || "dddd, d MMMM"
    readonly property bool calendar: options.calendar !== false
    readonly property int weekStart: options.week_start === undefined ? 1 : options.week_start
    readonly property var colors: tilegram.config.palette
    property date now: new Date()
    property int monthOffset: 0
    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + monthOffset, 1)
    readonly property real scale: Math.max(0.6, Math.min(width / 320, height / 360, 2))

    implicitWidth: 260
    implicitHeight: calendar ? 330 : 140
    color: filled ? colors.surface : "transparent"

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Column {
        anchors.centerIn: parent
        spacing: 14 * root.scale

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, root.timeFormat)
            color: root.colors.text
            font.pixelSize: 56 * root.scale
            font.weight: Font.Light
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.now.toLocaleDateString(Qt.locale(), root.dateFormat)
            color: root.colors.accent
            font.pixelSize: 14 * root.scale
        }

        Item {
            visible: root.calendar
            width: 1
            height: 4 * root.scale
        }

        Text {
            visible: root.calendar
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale().standaloneMonthName(root.shown.getMonth()) + " " + root.shown.getFullYear()
            color: root.colors.text
            font.pixelSize: 13 * root.scale
            font.bold: true

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.monthOffset = 0
            }
        }

        Grid {
            id: grid

            readonly property int first: (root.shown.getDay() - root.weekStart + 7) % 7
            readonly property int days: new Date(root.shown.getFullYear(), root.shown.getMonth() + 1, 0).getDate()
            readonly property real cell: 30 * root.scale

            visible: root.calendar
            anchors.horizontalCenter: parent.horizontalCenter
            columns: 7

            Repeater {
                model: 7
                delegate: Text {
                    required property int index
                    width: grid.cell
                    height: grid.cell * 0.8
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName((index + root.weekStart) % 7, Locale.ShortFormat)
                    color: root.colors.text
                    opacity: 0.5
                    font.pixelSize: 11 * root.scale
                }
            }

            Repeater {
                model: 42
                delegate: Item {
                    required property int index
                    readonly property int day: index - grid.first + 1
                    readonly property bool inMonth: day >= 1 && day <= grid.days
                    readonly property bool today: inMonth && root.monthOffset === 0
                        && day === root.now.getDate()

                    width: grid.cell
                    height: grid.cell
                    visible: index < Math.ceil((grid.first + grid.days) / 7) * 7

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.8
                        height: width
                        radius: width / 2
                        color: root.colors.accent
                        visible: parent.today
                    }

                    Text {
                        anchors.centerIn: parent
                        text: parent.inMonth ? parent.day : ""
                        color: parent.today ? root.colors.surface : root.colors.text
                        readonly property int weekday: (parent.index + root.weekStart) % 7
                        opacity: (weekday === 0 || weekday === 6) && !parent.today ? 0.6 : 1
                        font.pixelSize: 12 * root.scale
                        font.bold: parent.today
                    }
                }
            }
        }
    }

    WheelHandler {
        onWheel: event => root.monthOffset += event.angleDelta.y > 0 ? -1 : 1
    }
}
