// A todo list in a text file: lines "[ ] task" or "[x] task", so it
// can be edited in an editor too. An example of the File type.
// [widgets.todo]
// file = "todo.txt"            # in Tilegram's data folder, or "~/todo.txt"
// title = "Todo"
// Click a task to check it, right click removes it, Enter in the field adds one.
import QtQuick
import Tilegram

Rectangle {
    id: root

    property bool filled: true
    property var options: ({})
    readonly property var colors: tilegram.config.palette
    property var items: []

    implicitWidth: 300
    implicitHeight: 320
    color: filled ? colors.surface : "transparent"

    File {
        id: file
        path: root.options.file || "todo.txt"
        onTextChanged: root.items = root.parse(text)
    }

    function parse(text) {
        const result = []
        for (const line of text.split("\n")) {
            const match = /^\s*\[( |x|X)\]\s*(.*)$/.exec(line)
            if (match && match[2])
                result.push({ done: match[1] !== " ", text: match[2] })
            else if (line.trim())
                result.push({ done: false, text: line.trim() })
        }
        return result
    }

    function save(list) {
        root.items = list
        file.write(list.map(item => (item.done ? "[x] " : "[ ] ") + item.text).join("\n") + "\n")
    }

    Text {
        x: 14
        y: 10
        text: (root.options.title || "Todo") + "  "
            + root.items.filter(item => !item.done).length + "/" + root.items.length
        color: root.colors.accent
        font.pixelSize: 12
        font.bold: true
    }

    ListView {
        id: list
        anchors.fill: parent
        anchors.topMargin: 32
        anchors.bottomMargin: 44
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        clip: true
        model: root.items
        delegate: Rectangle {
            required property var modelData
            required property int index
            width: list.width
            height: 26
            radius: 4
            color: area.containsMouse ? Qt.alpha(root.colors.text, 0.06) : "transparent"

            Rectangle {
                id: box
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                radius: 3
                color: modelData.done ? root.colors.accent : "transparent"
                border.width: modelData.done ? 0 : 1
                border.color: root.colors.muted
            }

            Text {
                anchors.left: box.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.text
                color: modelData.done ? root.colors.muted : root.colors.text
                font.pixelSize: 13
                font.strikeout: modelData.done
                elide: Text.ElideRight
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    const list = root.items.slice()
                    if (mouse.button === Qt.RightButton)
                        list.splice(index, 1)
                    else
                        list[index] = { done: !modelData.done, text: modelData.text }
                    root.save(list)
                }
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 10
        height: 28
        radius: 6
        color: Qt.alpha(root.colors.text, 0.06)

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: root.colors.text
            font.pixelSize: 13
            clip: true
            onAccepted: {
                if (text.trim()) {
                    root.save(root.items.concat([{ done: false, text: text.trim() }]))
                    text = ""
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !input.text && !input.activeFocus
                text: "Add…"
                color: root.colors.muted
                font.pixelSize: 13
            }
        }
    }
}
