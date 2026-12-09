import QtQuick
import qs.services
import qs.stage

// Screenshots. The stage leaves first, so it is never in the picture.
ListPanel {
    id: panel
    title: "CAPTURE"
    icon: "camera"
    panelWidth: 520
    placeholder: "region, window, display"
    hints: [["↑↓", "PICK"], ["⏎", "SHOOT"], ["ESC", "CLOSE"]]

    items: [
        { key: "select", title: "Region", subtitle: "drag a rectangle", icon: "crop", keys: ["PRINT"] },
        { key: "window", title: "Window", subtitle: "the focused window", icon: "app-window", keys: ["SHIFT", "PRINT"] },
        { key: "full", title: "Display", subtitle: "every screen", icon: "monitor", keys: ["CTRL", "PRINT"] },
        { key: "delay", title: "Display in 5 seconds", subtitle: "time to open a menu", icon: "timer" }
    ]

    onActivated: row => {
        Riso.close()
        Riso.runAfter([Paths.tool("riso-screenshot"), row.key], 350)
    }
}
