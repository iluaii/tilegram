// Theme menu: Alt+T or the theme_menu command. Built into the client and works
// with any shell. Arrows try a theme right away, Enter keeps it,
// Esc brings the previous one back.
import QtQuick
import Tilegram

Overlay {
    id: picker

    readonly property var colors: tilegram.config.palette
    readonly property int current: {
        const list = tilegram.themes
        for (let i = 0; i < list.length; ++i)
            if (list[i].path === tilegram.theme)
                return i
        return 0
    }

    function step(delta) {
        const list = tilegram.themes
        const next = (current + delta + list.length) % list.length
        tilegram.setTheme(list[next].path)
    }

    anchors.fill: parent
    z: 1000
    // Appears and goes away smoothly: the menu grows a little and fades in
    // over a blurred, dimmed window.
    property real shown: tilegram.themeMenu ? 1 : 0
    Behavior on shown {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    visible: shown > 0

    onVisibleChanged: if (visible) themes.forceActiveFocus()

    Backdrop {
        id: backdrop
        anchors.fill: parent
        blur: 24
        opacity: picker.shown
    }
    // A tried theme changes the window under the menu: blur it again.
    Connections {
        target: tilegram
        function onConfigChanged() { if (picker.visible) Qt.callLater(backdrop.refresh) }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha("#000000", 0.35 * picker.shown)
        TapHandler { onTapped: tilegram.closeThemeMenu(true) }
    }

    Rectangle {
        id: card
        width: Math.min(parent.width - 40, 460)
        height: Math.min(parent.height - 80, header.height + themes.contentHeight + footer.height + warning.height + 54)
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((parent.height - height) / 3)
        radius: 16
        opacity: picker.shown
        scale: 0.94 + 0.06 * picker.shown
        color: Qt.alpha(picker.colors.surface, 1)
        border.width: 1
        border.color: Qt.alpha(picker.colors.muted, 0.6)
        TapHandler {}

        Column {
            id: header
            x: 18
            y: 14
            width: parent.width - 36
            spacing: 2
            Text {
                text: "Themes"
                color: picker.colors.text
                font.pixelSize: 16
                font.bold: true
            }
            Text {
                text: "↑ ↓ try · Enter keep · Esc revert"
                color: picker.colors.muted
                font.pixelSize: 11
            }
        }

        ListView {
            id: themes
            anchors.top: header.bottom
            anchors.topMargin: 10
            anchors.bottom: restartBox.visible ? restartBox.top
                : warning.visible ? warning.top : footer.top
            anchors.bottomMargin: 10
            x: 8
            width: parent.width - 16
            clip: true
            spacing: 2
            model: tilegram.themes
            currentIndex: picker.current
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            focus: true

            Keys.onUpPressed: picker.step(-1)
            Keys.onDownPressed: picker.step(1)
            Keys.onReturnPressed: tilegram.closeThemeMenu(true)
            Keys.onEnterPressed: tilegram.closeThemeMenu(true)
            Keys.onEscapePressed: tilegram.closeThemeMenu(false)

            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool active: index === picker.current
                width: ListView.view.width
                height: description.visible ? 50 : 36
                radius: 10
                color: active ? Qt.alpha(picker.colors.accent, 0.18)
                    : hover.hovered ? Qt.alpha(picker.colors.text, 0.06)
                    : "transparent"

                Rectangle {
                    visible: row.active
                    x: 0
                    width: 3
                    height: parent.height - 16
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 1.5
                    color: picker.colors.accent
                }
                Column {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 28
                    Text {
                        width: parent.width
                        text: row.modelData.name
                        color: row.active ? picker.colors.accent : picker.colors.text
                        font.pixelSize: 13
                        font.bold: row.active
                        elide: Text.ElideRight
                    }
                    Text {
                        id: description
                        width: parent.width
                        visible: text !== ""
                        text: row.modelData.description
                        color: row.active ? Qt.alpha(picker.colors.text, 0.75) : picker.colors.muted
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
                HoverHandler { id: hover }
                TapHandler {
                    onTapped: tilegram.setTheme(row.modelData.path)
                    onDoubleTapped: tilegram.closeThemeMenu(true)
                }
            }
        }

        // Telegram builds its font and message shape once, at startup.
        Rectangle {
            id: restartBox
            visible: tilegram.restartNeeded
            anchors.bottom: warning.visible ? warning.top : footer.top
            anchors.bottomMargin: 8
            x: 12
            width: parent.width - 24
            height: visible ? Math.max(restartText.implicitHeight, restartButton.height) + 14 : 0
            radius: 8
            color: Qt.alpha(picker.colors.accent, 0.12)
            border.width: 1
            border.color: Qt.alpha(picker.colors.accent, 0.45)
            Text {
                id: restartText
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 24 - (restartButton.visible ? restartButton.width : 0)
                wrapMode: Text.Wrap
                font.pixelSize: 11
                color: picker.colors.text
                text: "This theme's font and message shape apply after a restart."
            }
            Rectangle {
                id: restartButton
                visible: tilegram.canRestart
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                width: restartLabel.implicitWidth + 18
                height: restartLabel.implicitHeight + 8
                radius: 6
                color: restartHover.hovered ? Qt.alpha(picker.colors.accent, 0.35) : Qt.alpha(picker.colors.accent, 0.22)
                Text {
                    id: restartLabel
                    anchors.centerIn: parent
                    text: "Restart"
                    font.pixelSize: 11
                    font.bold: true
                    color: picker.colors.text
                }
                HoverHandler { id: restartHover }
                TapHandler {
                    onTapped: {
                        // Keep the theme being tried, then restart.
                        tilegram.closeThemeMenu(true)
                        tilegram.restart()
                    }
                }
            }
        }

        Rectangle {
            id: warning
            readonly property var keys: tilegram.themeShadowed
            visible: keys.length > 0
            anchors.bottom: footer.top
            anchors.bottomMargin: 8
            x: 12
            width: parent.width - 24
            height: visible ? warningText.implicitHeight + 14 : 0
            radius: 8
            color: Qt.alpha("#ffb020", 0.14)
            border.width: 1
            border.color: Qt.alpha("#ffb020", 0.5)
            Text {
                id: warningText
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 16
                wrapMode: Text.Wrap
                font.pixelSize: 11
                color: picker.colors.text
                text: "config.toml overrides the theme: "
                    + warning.keys.slice(0, 6).join(", ")
                    + (warning.keys.length > 6 ? " and " + (warning.keys.length - 6) + " more" : "")
                    + ". Remove these keys or source from config.toml to apply the whole theme."
            }
        }

        Text {
            id: footer
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            x: 18
            width: parent.width - 36
            text: "Your themes: ~/.config/tilegram/themes/*.toml or the config.toml folder. "
                + "Keys from config.toml win over the theme."
            color: picker.colors.muted
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
    }
}
