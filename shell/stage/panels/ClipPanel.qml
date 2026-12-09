import QtQuick
import qs.services
import qs.stage
import "../../notices/markup.js" as Markup

// Clipboard history: what was copied this session, newest first. It lives in
// the shell's memory only; secrets a password manager marks are never kept.
ListPanel {
    id: panel
    title: "CLIPBOARD"
    icon: "clipboard-list"
    panelWidth: 680
    placeholder: Settings.clipboard ? "search what you copied" : "clipboard history is off (SUPER+CTRL+O)"
    removable: true
    hints: [["↑↓", "PICK"], ["⏎", "COPY"], ["DEL", "FORGET"], ["CTRL+DEL", "ALL"], ["ESC", "CLOSE"]]
    emptyText: Settings.clipboard ? "NOTHING COPIED" : "HISTORY OFF"
    emptyHint: Settings.clipboard ? "Copy something: it shows up here, in memory only." : ""

    property double now: Date.now()

    items: Clip.items.map((c, i) => {
        const flat = c.text.replace(/\s+/g, " ").trim()
        const lines = c.text.split("\n").length
        return {
            key: String(i), index: i, text: c.text, title: flat.substring(0, 160), mono: true,
            subtitle: c.text.length + " chars" + (lines > 1 ? " · " + lines + " lines" : "")
                      + " · " + Markup.ago(c.time, panel.now).toLowerCase(),
            icon: /^https?:\/\//.test(flat) ? "globe" : /^[0-9.:\/]+$/.test(flat) ? "network" : lines > 1 ? "file-text" : "copy",
            hint: "⏎"
        }
    })

    onActivated: row => {
        Clip.copy(row.text)
        Riso.osd("copy", 1, false, row.title.substring(0, 40))
        Riso.close()
    }
    onRemoved: row => Clip.remove(row.index)
    onCleared: Clip.clear()
}
