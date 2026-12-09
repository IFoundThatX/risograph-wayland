import QtQuick
import Quickshell
import Quickshell.I3
import qs.services
import qs.stage

// Every open window, on every workspace: Enter goes there.
ListPanel {
    id: panel
    title: "WINDOWS"
    icon: "layers"
    panelWidth: 660
    placeholder: "title, program or workspace"
    hints: [["↑↓", "PICK"], ["⏎", "GO"], ["ESC", "CLOSE"]]
    emptyText: "NO WINDOWS"
    emptyHint: "Every workspace is empty."
    searchKeys: r => [r.title || "", r.cls || "", r.workspace || ""]

    property var windows: []

    function iconFor(cls) {
        const e = cls ? DesktopEntries.heuristicLookup(cls) : null
        if (!e || !e.icon) return ""
        return e.icon.startsWith("/") ? "file://" + e.icon : Quickshell.iconPath(e.icon, true)
    }

    items: windows.map(w => ({
        key: String(w.id), id: w.id, title: w.title || w.cls || "untitled", cls: w.cls, workspace: w.workspace,
        subtitle: (w.cls || w.instance || "no class").toLowerCase() + (w.focused ? " · focused" : ""),
        image: iconFor(w.cls), icon: "app-window",
        badge: w.urgent ? "!" + w.workspace : w.workspace, badgeTone: w.urgent ? "alert" : ""
    }))

    Component.onCompleted: Wm.readWindows()

    Connections {
        target: Wm
        function onWindowsRead(list) { panel.windows = list }
    }

    onActivated: row => {
        Riso.close()
        Riso.dispatchAfter("[con_id=" + row.id + "] focus", 120)
    }
}
