import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.stage
import "../keys.js" as KeySheet

// Every key, read from ~/.config/sway/keybindings itself. Enter runs the
// binding's command, so the sheet doubles as a command palette.
ListPanel {
    id: panel
    title: "KEYS"
    icon: "keyboard"
    panelWidth: 780
    rowHeight: 40
    maxRows: 11
    placeholder: "what does SUPER+… do? or: screenshot, workspace, notice…"
    hints: [["↑↓", "PICK"], ["⏎", "RUN IT"], ["ESC", "CLOSE"]]
    searchKeys: r => [r.title || "", (r.keys || []).join(" "), r.subtitle || "", r.section || ""]
    emptyText: "NO SUCH KEY"

    property var sheet: []

    items: {
        const out = []
        let section = ""
        for (const k of sheet) {
            if (k.section !== section) {
                section = k.section
                out.push({ kind: "section", title: section })
            }
            out.push({ key: out.length, title: k.what, subtitle: panel.plain(k.command), keys: k.keys,
                       section: k.section, command: k.command, icon: iconFor(k.command) })
        }
        return out
    }

    // the command as a person reads it: no exec flags, no $riso/ path, and
    // the shell's own commands under the name you would type in a terminal
    function plain(c) {
        return String(c).replace(/^exec\s+(--no-startup-id\s+)?/, "")
            .replace(/\$riso\//g, "")
            .replace(/^nop riso /, "riso-ctl ")
    }

    function iconFor(c) {
        if (/riso-launch terminal|tmux/.test(c)) return "square-terminal"
        if (/screenshot|capture/.test(c)) return "camera"
        if (/workspace/.test(c)) return "layout-grid"
        if (/volume|Audio/.test(c)) return "volume-2"
        if (/notice|dismiss|restore|history|DND/.test(c)) return "bell"
        if (/lock/.test(c)) return "lock"
        if (/focus|move/.test(c)) return "arrow-right"
        if (/resize/.test(c)) return "crop"
        if (/kill/.test(c)) return "x"
        if (/^nop riso/.test(c)) return "sparkles"
        return "command"
    }

    onActivated: row => {
        Riso.close()
        Riso.dispatchAfter(row.command, 250)
    }

    FileView {
        path: Paths.env("XDG_CONFIG_HOME", Paths.home + "/.config") + "/sway/keybindings"
        printErrors: false
        onLoaded: panel.sheet = KeySheet.parse(this.text())
    }
}
