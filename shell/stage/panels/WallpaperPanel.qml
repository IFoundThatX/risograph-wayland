import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.stage

// Backgrounds: the compositions (recoloured to the theme) and your own images
// (~/.local/share/risograph/wallpapers). Previews come from riso-preview's
// cache; missing ones are drawn once and stream in as they are ready.
ListPanel {
    id: panel
    title: "BACKGROUND"
    icon: "image"
    panelWidth: 600
    rowHeight: 76
    maxRows: 7
    placeholder: "compositions and images"
    hints: [["↑↓", "PICK"], ["⏎", "SET"], ["ESC", "CLOSE"]]
    emptyText: "DRAWING PREVIEWS"
    emptyHint: "riso-preview renders each composition once; they are cached after that."

    property var found: []
    property string current: ""

    items: found.map(w => ({
        key: w.name, title: w.name.replace(/\.[a-z]+$/i, "").replace(/[-_]/g, " ").toUpperCase(),
        subtitle: w.personal ? "your image · " + w.name : "composition · in " + Theme.name,
        thumb: w.path ? "file://" + w.path : "", icon: "image",
        badge: w.name === panel.current || w.name.replace(/\.svg$/, "") === panel.current ? "ON" : "", badgeTone: "ok"
    }))

    onActivated: row => {
        Riso.tool("riso-wallpaper-set", [row.key])
        current = row.key
        Riso.osd("copy", 1, false, "BACKGROUND  " + row.title)
    }

    Process {
        running: true
        command: [Paths.tool("riso-preview"), "all"]
        stdout: SplitParser {
            onRead: line => {
                const t = line.split("\t")
                if (t.length < 2) return
                panel.found = panel.found.concat([{ name: t[0], path: t[1], personal: t[2] === "personal" }])
            }
        }
    }

    FileView {
        path: Paths.conf + "/wallpaper"
        printErrors: false
        onLoaded: panel.current = this.text().trim()
    }
}
