// Shared state of tray drawers: the tray cell in the main scene and
// the drawer itself in the overlay see the same object.
pragma Singleton
import QtQuick

QtObject {
    // The open widget, empty — the drawer is closed.
    property string name: ""
    // The cell under the mouse: the drawer opens after [drawer] open_delay_ms.
    property string wanted: ""
    // Rectangles in the shell window's coordinates, computed on open:
    // the tray may still be animating while cells are created.
    property rect cell
    property rect tray
    property bool cellHovered: false
    property bool drawerHovered: false
    // Opened by a click and doesn't close when the mouse leaves.
    property bool pinned: false
    // The tray background and the widget cells in it, by name.
    property Item trayItem
    property var cells: ({})

    function place(widget, item) {
        const next = Object.assign({}, cells)
        next[widget] = item
        cells = next
    }

    function measure(widget) {
        const map = item => item.mapToItem(null, 0, 0, item.width, item.height)
        if (trayItem)
            tray = map(trayItem)
        const item = cells[widget]
        cell = item && item.visible ? map(item) : tray
    }

    function hover(widget, on, delayed) {
        if (on) {
            measure(widget)
            wanted = widget
            cellHovered = true
            // While one drawer is open, neighbouring ones open at once.
            if (!delayed || name !== "")
                show(widget)
        } else if (wanted === widget) {
            wanted = ""
            cellHovered = false
        }
    }

    function show(widget) {
        if (name !== widget)
            pinned = false
        name = widget
    }

    function toggle(widget) {
        if (name === widget && pinned) {
            close()
            return
        }
        measure(widget)
        name = widget
        pinned = true
    }

    // The drawer <name> command: the widget may not be in the tray, then the
    // drawer slides out from the middle of the tray.
    function request(widget) {
        toggle(widget)
    }

    function close() {
        name = ""
        wanted = ""
        pinned = false
        cellHovered = false
        drawerHovered = false
    }
}
