// Help: F1 or the help command. Built into the client and works with any
// shell. Lists the binds of the final config, grouped and folded: binds that
// differ only by a digit or an arrow share one row. Esc, F1 or a click
// outside closes it.
import QtQuick
import Tilegram

Overlay {
    id: help

    readonly property var colors: tilegram.config.palette

    anchors.fill: parent
    z: 1000
    property real shown: tilegram.helpMenu ? 1 : 0
    Behavior on shown {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    visible: shown > 0

    onVisibleChanged: if (visible) list.forceActiveFocus()

    // What a command does, in words, and where it goes. Commands with an
    // argument that only picks a target (a digit, a direction) share a row.
    function describe(command) {
        const parts = command.split(/\s+/)
        const verb = parts[0]
        const arg = parts.slice(1).join(" ")
        const simple = {
            tray_prev: ["tray_step", "Tray", "Previous / next tray item"],
            tray_next: ["tray_step", "Tray", "Previous / next tray item"],
            tray_mode: ["tray_mode", "Tray", "Chats ↔ folders"],
            close: ["close", "Panels", "Close panel"],
            split: ["split", "Panels", "Open next chat as a split"],
            replace: ["replace", "Panels", "Open next chat in place"],
            theme_menu: ["theme_menu", "Look", "Theme menu"],
            reload: ["reload", "Tilegram", "Reload config"],
            help: ["help", "Tilegram", "This help"],
            chat_list: ["chat_list", "Telegram", "Chat list"],
            settings: ["settings", "Telegram", "Settings"],
            search: ["search", "Telegram", "Search"],
            info: ["info", "Telegram", "Chat info"]
        }
        if (simple[verb])
            return simple[verb]
        switch (verb) {
        case "tray_slot": return ["tray_slot " + parts.slice(2).join(" "), "Tray", "Open tray item"]
        case "tray_scroll": return ["tray_scroll", "Tray", "Scroll tray"]
        case "focus": return ["focus", "Panels", "Move focus"]
        case "swap": return ["swap", "Panels", "Swap panels"]
        case "desk": return ["desk", "Desks", "Switch desk"]
        case "move_to_desk": return ["move_to_desk", "Desks", "Move panel to desk"]
        case "widget": return [command, "Widgets", arg.charAt(0).toUpperCase() + arg.slice(1)]
        case "drawer": return [command, "Widgets", "Drawer: " + arg]
        case "theme": return ["theme", "Look", "Switch theme"]
        case "open": return [command, "Chats", "Open chat " + arg]
        case "folder": return [command, "Chats", "Folder " + arg]
        case "sound": return [command, "Other", "Sound: " + arg]
        case "shell": return [command, "Other", "Shell: " + arg]
        case "exec": return [command, "Other", "Run: " + arg]
        }
        return [command, "Other", command]
    }

    readonly property var glyphs: ({
        "Left": "←", "Right": "→", "Up": "↑", "Down": "↓",
        "Return": "Enter", "Backspace": "⌫"
    })
    readonly property var digits: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
    readonly property var arrows: ["Left", "Right", "Up", "Down"]

    // "Ctrl+Alt+Left" → { mods: "Ctrl+Alt", key: "Left" }; "Alt++" keeps the plus.
    function split(sequence) {
        const at = sequence.lastIndexOf("+", sequence.length - 2)
        return at < 0
            ? { mods: "", key: sequence }
            : { mods: sequence.slice(0, at), key: sequence.slice(at + 1) }
    }

    // Keys of one row: combos with the same modifiers fold into one chip run.
    function fold(keys) {
        const byMods = []
        for (const sequence of keys) {
            const s = split(sequence)
            let entry = byMods.find(e => e.mods === s.mods)
            if (!entry) {
                entry = { mods: s.mods, keys: [] }
                byMods.push(entry)
            }
            if (!entry.keys.includes(s.key))
                entry.keys.push(s.key)
        }
        return byMods.map(e => {
            let label
            if (e.keys.length === 10 && digits.every(d => e.keys.includes(d)))
                label = "1 … 0"
            else if (e.keys.length > 1 && e.keys.every(k => digits.includes(k)))
                label = e.keys.join(" ")
            else
                label = e.keys.map(k => glyphs[k] || k).join(" ")
            return { mods: e.mods === "" ? [] : e.mods.split("+"), key: label }
        })
    }

    readonly property var order: ["Panels", "Tray", "Widgets", "Look", "Chats",
        "Desks", "Telegram", "Tilegram", "Other"]

    readonly property var sections: {
        const rows = {}
        const list = []
        for (const bind of tilegram.binds) {
            if (!bind.command)
                continue
            const [id, section, label] = describe(bind.command)
            let row = rows[id]
            if (!row) {
                row = rows[id] = { section: section, label: label, keys: [] }
                list.push(row)
            }
            row.keys = row.keys.concat(bind.keys)
        }
        const mouse = tilegram.config.mouse || {}
        const mouseRow = (entry, label) => {
            if (!entry || !entry.button)
                return
            const flags = entry.modifiers
            const mods = []
            if (flags & 0x04000000) mods.push("Ctrl")
            if (flags & 0x08000000) mods.push("Alt")
            if (flags & 0x02000000) mods.push("Shift")
            if (flags & 0x10000000) mods.push("Super")
            const button = entry.button === 1 ? "Left drag"
                : entry.button === 2 ? "Right drag" : "Middle drag"
            list.push({ section: "Panels", label: label,
                chips: [{ mods: mods, key: button }] })
        }
        mouseRow(mouse.move, "Move panel")
        mouseRow(mouse.resize, "Resize panel")

        const result = []
        for (const name of order) {
            const items = list.filter(r => r.section === name).map(r => ({
                label: r.label,
                chips: r.chips || fold(r.keys)
            }))
            if (items.length > 0)
                result.push({ name: name, items: items })
        }
        return result
    }

    Backdrop {
        anchors.fill: parent
        blur: 24
        opacity: help.shown
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha("#000000", 0.35 * help.shown)
        TapHandler { onTapped: tilegram.closeHelp() }
    }

    Rectangle {
        id: card
        width: Math.min(parent.width - 40, 520)
        height: Math.min(parent.height - 60, header.height + list.contentHeight + footer.height + 46)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((parent.height - height) / 3)
        radius: 16
        opacity: help.shown
        scale: 0.94 + 0.06 * help.shown
        color: help.colors.surface
        border.width: 1
        border.color: Qt.alpha(help.colors.muted, 0.6)
        TapHandler {}

        Column {
            id: header
            x: 20
            y: 16
            width: parent.width - 40
            spacing: 2
            Text {
                text: "Key bindings"
                color: help.colors.text
                font.pixelSize: 16
                font.bold: true
            }
            Text {
                text: "Change them in Telegram settings → Tilegram, or [binds] in config.toml"
                color: help.colors.muted
                font.pixelSize: 11
                width: parent.width
                elide: Text.ElideRight
            }
        }

        ListView {
            id: list
            anchors.top: header.bottom
            anchors.topMargin: 8
            anchors.bottom: footer.top
            anchors.bottomMargin: 8
            x: 12
            width: parent.width - 24
            clip: true
            model: help.sections
            boundsBehavior: Flickable.StopAtBounds
            focus: true

            Keys.onEscapePressed: tilegram.closeHelp()
            Keys.onReturnPressed: tilegram.closeHelp()
            Keys.onUpPressed: list.flick(0, 800)
            Keys.onDownPressed: list.flick(0, -800)

            delegate: Column {
                id: section
                required property var modelData
                width: ListView.view.width
                topPadding: 8
                bottomPadding: 2

                Text {
                    leftPadding: 8
                    bottomPadding: 4
                    text: section.modelData.name.toUpperCase()
                    color: help.colors.accent
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.2
                }

                Repeater {
                    model: section.modelData.items
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        width: section.width
                        height: 30
                        radius: 8
                        color: hover.hovered ? Qt.alpha(help.colors.text, 0.06) : "transparent"
                        HoverHandler { id: hover }

                        Text {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - chips.width - 24
                            text: row.modelData.label
                            color: help.colors.text
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }

                        Row {
                            id: chips
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Repeater {
                                model: row.modelData.chips
                                delegate: Row {
                                    id: combo
                                    required property var modelData
                                    spacing: 3
                                    Repeater {
                                        model: combo.modelData.mods.concat([combo.modelData.key])
                                        delegate: Rectangle {
                                            id: chip
                                            required property string modelData
                                            required property int index
                                            readonly property bool last: index === combo.modelData.mods.length
                                            width: Math.max(22, label.implicitWidth + 12)
                                            height: 20
                                            radius: 5
                                            color: last ? Qt.alpha(help.colors.accent, 0.16)
                                                : Qt.alpha(help.colors.text, 0.07)
                                            border.width: 1
                                            border.color: last ? Qt.alpha(help.colors.accent, 0.45)
                                                : Qt.alpha(help.colors.muted, 0.35)
                                            Text {
                                                id: label
                                                anchors.centerIn: parent
                                                text: chip.modelData
                                                color: chip.last ? help.colors.accent : help.colors.text
                                                font.pixelSize: 11
                                                font.bold: chip.last
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            id: footer
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            x: 20
            width: parent.width - 40
            text: (tilegram.binds.some(b => b.keys.some(k => k.startsWith("Tab+")))
                ? "Tab binds: hold Tab, then press the key. " : "") + "Esc or F1 closes."
            color: help.colors.muted
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
    }
}
