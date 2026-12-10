// Notes: the text saves itself to notes.txt in Tilegram's data folder
// (on Linux ~/.local/share/tilegram/widgets). Opens with the
// `widget notes` command. Settings in [widgets.notes]: file and title. Second
// notes: [widgets.work] source = "notes", file = "work.txt".
import QtQuick
import Tilegram

Rectangle {
    id: root

    // false — no card of its own: on the background and in a tray drawer.
    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette

    implicitWidth: 320
    implicitHeight: 280
    color: filled ? root.colors.surface : "transparent"

    File {
        id: file
        path: root.options.file || "notes.txt"
        // The file changed outside — show it if nothing is being edited here.
        onTextChanged: if (!save.running && edit.text !== text) edit.text = text
    }

    Timer {
        id: save
        interval: 600
        onTriggered: file.write(edit.text)
    }

    Text {
        x: 14
        y: 10
        text: root.options.title || "Notes"
        color: root.colors.accent
        font.pixelSize: 12
        font.bold: true
    }

    Flickable {
        id: flick
        anchors.fill: parent
        anchors.topMargin: 32
        anchors.margins: 14
        contentWidth: width
        contentHeight: edit.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        function ensureVisible(r) {
            if (contentY >= r.y)
                contentY = r.y
            else if (contentY + height <= r.y + r.height)
                contentY = r.y + r.height - height
        }

        TextEdit {
            id: edit
            width: flick.width
            color: root.colors.text
            selectionColor: root.colors.accent
            selectedTextColor: root.colors.surface
            font.pixelSize: 13
            wrapMode: TextEdit.Wrap
            focus: true
            text: file.text
            onTextChanged: if (activeFocus) save.restart()
            onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)

            Text {
                visible: !edit.text && !edit.activeFocus
                text: "Write here…"
                color: root.colors.text
                opacity: 0.4
                font: edit.font
            }
        }
    }

    MouseArea {
        anchors.fill: flick
        z: -1
        onClicked: edit.forceActiveFocus()
    }

    Component.onDestruction: if (save.running) file.write(edit.text)
}
