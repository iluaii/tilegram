// Media player: what's playing in any MPRIS player (browsers, Spotify, mpv,
// KDE and GNOME players), cover art, seeking and buttons. Linux.
// [widgets.media] player — the preferred player, part of its name: "spotify".
import QtQuick
import Tilegram

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette

    implicitWidth: 340
    implicitHeight: 150
    color: filled ? colors.surface : "transparent"

    function time(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    Media {
        id: media
        player: root.options.player || ""
    }

    Text {
        anchors.centerIn: parent
        visible: !media.available
        text: "Nothing is playing"
        color: root.colors.text
        opacity: 0.6
        font.pixelSize: 13
    }

    Item {
        anchors.fill: parent
        anchors.margins: root.filled ? 14 : 0
        visible: media.available

        Rectangle {
            id: cover
            width: 96
            height: 96
            radius: 10
            color: Qt.alpha(root.colors.text, 0.08)
            clip: true

            Image {
                anchors.fill: parent
                source: media.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(192, 192)
            }
            Text {
                anchors.centerIn: parent
                visible: media.artUrl === ""
                text: "♪"
                color: root.colors.accent
                font.pixelSize: 36
            }
        }

        Column {
            anchors.left: cover.right
            anchors.leftMargin: 14
            anchors.right: parent.right
            anchors.top: cover.top
            spacing: 2

            Text {
                width: parent.width
                textFormat: Text.PlainText
                text: media.title || media.identity
                color: root.colors.text
                font.pixelSize: 14
                font.bold: true
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                textFormat: Text.PlainText
                text: media.artist
                color: root.colors.accent
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: media.album !== ""
                textFormat: Text.PlainText
                text: media.album
                color: root.colors.text
                opacity: 0.6
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            Row {
                topPadding: 6
                spacing: 6

                Repeater {
                    model: [
                        { glyph: "⏮", action: () => media.previous() },
                        { glyph: media.playing ? "⏸" : "▶", action: () => media.playPause() },
                        { glyph: "⏭", action: () => media.next() },
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: index === 1 ? 40 : 32
                        height: 32
                        radius: 16
                        color: index === 1 ? root.colors.accent
                            : button.containsMouse ? Qt.alpha(root.colors.text, 0.12) : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.glyph
                            color: parent.index === 1 ? root.colors.surface : root.colors.text
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: button
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: parent.modelData.action()
                        }
                    }
                }
            }
        }

        // Position: a click on the bar seeks.
        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 18
            visible: media.length > 0

            Text {
                id: elapsed
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.time(media.position)
                color: root.colors.text
                opacity: 0.6
                font.pixelSize: 10
                font.features: { "tnum": 1 }
            }
            Text {
                id: total
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.time(media.length)
                color: root.colors.text
                opacity: 0.6
                font.pixelSize: 10
                font.features: { "tnum": 1 }
            }
            Rectangle {
                id: track
                anchors.left: elapsed.right
                anchors.right: total.left
                anchors.margins: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 4
                radius: 2
                color: Qt.alpha(root.colors.text, 0.12)

                Rectangle {
                    width: parent.width * Math.min(1, media.position / Math.max(1, media.length))
                    height: parent.height
                    radius: 2
                    color: root.colors.accent
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => media.seek(media.length * mouse.x / width)
                }
            }
        }
    }
}
