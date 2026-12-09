import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.stage
import "../derive.js" as Derive

// Themes. Moving through the list lays each one over the whole shell (bar,
// balloons, this panel) before you commit; Enter applies it everywhere
// (riso-theme: sway, foot, kitty, GTK, tmux, nvim, the wallpaper), Escape
// puts the old one back.
ListPanel {
    id: panel
    title: "THEME"
    icon: "palette"
    panelWidth: 620
    placeholder: "browse themes: each one shows as you pass"
    hints: [["↑↓", "TRY ON"], ["⏎", "APPLY"], ["ESC", "KEEP"]]
    emptyText: "NO THEMES"
    emptyHint: "None found in " + Paths.conf + "/themes"

    property var themes: []             // [{ name, conf, roles }]

    items: themes.map(t => ({
        key: t.name, title: t.roles.NAME || t.name, roles: t.roles,
        subtitle: t.name + " · " + t.roles.VARIANT,
        icon: t.roles.VARIANT === "light" ? "sun" : "moon",
        swatches: [t.roles.BG, t.roles.ACCENT, t.roles.ALERT, t.roles.HILITE, t.roles.EXTRA],
        badge: t.name === Theme.theme ? "ON" : "", badgeTone: "ok"
    }))

    property var pending: null
    onSelected: row => {
        pending = row
        tryOn.restart()
    }

    Timer {
        id: tryOn
        interval: 90
        onTriggered: if (panel.pending) Theme.setPreview(panel.pending.key === Theme.theme ? null : panel.pending.roles)
    }

    onActivated: row => {
        tryOn.stop()
        Riso.tool("riso-theme", [row.key])
        Riso.close()
    }

    // every theme.conf, in one read
    Process {
        running: true
        command: ["sh", "-c", "for d in \"$1\"/*/; do n=${d%/}; n=${n##*/}; case $n in _*) continue ;; esac; "
                  + "[ -r \"$d/theme.conf\" ] || continue; printf '\\036%s\\n' \"$n\"; cat \"$d/theme.conf\"; echo; done",
                  "sh", Paths.conf + "/themes"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const block of this.text.split("\u001e")) {
                    const nl = block.indexOf("\n")
                    if (nl <= 0) continue
                    const name = block.substring(0, nl).trim()
                    const conf = Derive.parseConf(block.substring(nl + 1))
                    if (conf.VARIANT !== "dark" && conf.VARIANT !== "light") continue
                    out.push({ name: name, roles: Derive.roles(conf) })
                }
                // the one in use first, then by name
                out.sort((a, b) => (b.name === Theme.theme) - (a.name === Theme.theme) || a.name.localeCompare(b.name))
                panel.themes = out
            }
        }
    }
}
