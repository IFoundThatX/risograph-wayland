import QtQuick
import Quickshell
import qs.services
import qs.stage

// The target: type "10.10.11.42 box" and Enter. With one set: copy it as
// RHOST, copy an /etc/hosts line for it, or clear it. Recent targets are one
// key away.
ListPanel {
    id: panel
    title: "TARGET"
    icon: "crosshair"
    panelWidth: 600
    filterable: false
    placeholder: Target.active ? "new target: address [name]" : "address [name], e.g. 10.10.11.42 box"
    hints: [["↑↓", "PICK"], ["⏎", "DO IT"], ["ESC", "CLOSE"]]

    readonly property var typed: {
        const m = /^\s*(\S+)(?:\s+(.*?))?\s*$/.exec(query)
        if (!m) return null
        const ok = Target.valid(m[1]) && Target.validName(m[2] || "")
        return { address: m[1], name: m[2] || "", ok: ok }
    }

    property var recent: []

    items: {
        const out = []
        if (typed) {
            out.push(typed.ok
                ? { key: "set", title: "Set " + typed.address + (typed.name ? "  " + typed.name : ""), subtitle: "on the bar, and $RHOST / $TARGET in new shells",
                    icon: "crosshair", mono: true, badge: "SET", badgeTone: "alert", address: typed.address, name: typed.name }
                : { key: "bad", title: typed.address, subtitle: "an address: letters, digits, . : _ -; a name: letters, digits, . _ - and spaces",
                    icon: "triangle-alert", iconTone: "alert", mono: true, disabled: true })
        }
        if (Target.active) {
            out.push({ kind: "section", title: "CURRENT  " + Target.address + (Target.name ? "  " + Target.name.toUpperCase() : "") })
            out.push({ key: "rhost", title: "Copy " + Target.address, subtitle: "as RHOST", icon: "copy", mono: true })
            if (Target.name)
                out.push({ key: "hosts", title: Target.hostsLine("htb").replace("\t", "  "), subtitle: "copy an /etc/hosts line", icon: "file-text", mono: true })
            out.push({ key: "clear", title: "Clear the target", subtitle: "off the bar; new shells drop $RHOST", icon: "x", iconTone: "alert" })
        }
        const old = recent.filter(r => r.address !== Target.address || r.name !== Target.name)
        if (old.length) {
            out.push({ kind: "section", title: "RECENT" })
            for (const r of old.slice(0, 6))
                out.push({ key: "recent", title: r.address + (r.name ? "  " + r.name : ""), subtitle: "set it again", icon: "history",
                           mono: true, address: r.address, name: r.name })
        }
        return out
    }

    emptyText: "NO TARGET"
    emptyHint: "Type an address, and a name if it has one."

    onActivated: row => {
        switch (row.key) {
        case "set":
        case "recent":
            Target.apply(row.address, row.name)
            break
        case "rhost": Riso.copy(Target.address, "RHOST"); break
        case "hosts": Riso.copy(Target.hostsLine("htb"), "HOSTS"); break
        case "clear": Target.clear(); break
        }
        Riso.close()
    }

    WatchedFile {
        path: Paths.state + "/targets"
        onUpdated: {
            const out = []
            for (const l of text.split("\n")) {
                const p = l.trim().split(/\s+/)
                if (p[0]) out.push({ address: p[0], name: p.slice(1).join(" ") })
            }
            panel.recent = out
        }
    }
}
