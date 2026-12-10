// An example of your own shell: a sidebar with all chats of a folder, no tray.
// Copy the file to ~/.config/tilegram/shell.qml.
import QtQuick
import QtQuick.Controls
import Tilegram
import Tilegram.Ui

Item {
    id: root

    readonly property var colors: tilegram.config.palette

    Rectangle {
        anchors.fill: parent
        color: root.colors.canvas
    }

    Rectangle {
        id: side
        width: 220
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        color: root.colors.surface

        // Folders wrap onto more lines instead of running past the sidebar.
        Flow {
            id: folders
            x: 8
            y: 8
            width: side.width - 16
            spacing: 6
            Repeater {
                model: tilegram.folders
                delegate: Text {
                    required property var modelData
                    textFormat: Text.PlainText
                    text: modelData.name
                    color: modelData.active ? root.colors.accent : root.colors.text
                    font.pixelSize: 12
                    TapHandler { onTapped: tilegram.dispatch("folder " + modelData.id) }
                }
            }
        }

        ListView {
            anchors.top: folders.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            clip: true
            model: tilegram.chatModel
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle {
                required property var entry
                width: ListView.view.width
                height: 34
                color: entry.active ? Qt.alpha(root.colors.accent, 0.18) : "transparent"

                Image {
                    id: avatar
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    sourceSize: Qt.size(24, 24)
                    source: entry.avatar
                }
                Text {
                    anchors.left: avatar.right
                    anchors.leftMargin: 8
                    anchors.right: count.left
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: entry.name
                    elide: Text.ElideRight
                    color: root.colors.text
                }
                Text {
                    id: count
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.unread > 0 ? entry.unread : ""
                    color: root.colors.accent
                }
                TapHandler { onTapped: tilegram.dispatch("open " + entry.id + " toggle_any") }
            }
        }
    }

    ErrorBanner {
        id: error
        anchors.left: side.right
        anchors.right: parent.right
        anchors.bottom: parent.bottom
    }

    Workspace {
        anchors.fill: parent
        anchors.leftMargin: side.width
        anchors.bottomMargin: error.height
    }
}
