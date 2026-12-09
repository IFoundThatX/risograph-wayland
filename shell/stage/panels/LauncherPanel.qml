import QtQuick
import Quickshell
import qs.services
import qs.stage
import "../fuzzy.js" as Fuzzy
import "../calc.js" as Calc

// Apps, from the desktop entries the system already has (no cache to go
// stale: Quickshell watches the application folders itself).
//
//   text      fuzzy over name, description, keywords and command; what you
//             launch often and lately comes first
//   =expr     a calculator: Enter copies the answer (hex and binary too)
//   >command  runs it in a terminal that stays open
ListPanel {
    id: panel
    title: "APPS"
    icon: "app-window"
    panelWidth: 640
    placeholder: "apps, =2^16, >nmap -sV 10.10.11.5"
    filterable: false
    hints: [["↑↓", "PICK"], ["⏎", "LAUNCH"], ["=", "CALC"], [">", "RUN"], ["ESC", "CLOSE"]]
    emptyHint: "Nothing installed answers to that. Start with > to run it as a command."

    readonly property var apps: DesktopEntries.applications.values.filter(e => !e.noDisplay)
    readonly property string q: query.trim()

    function iconFor(e) {
        if (!e.icon) return ""
        return e.icon.startsWith("/") ? "file://" + e.icon : Quickshell.iconPath(e.icon, true)
    }

    function rowFor(e) {
        return {
            key: e.id, title: e.name, entry: e, image: iconFor(e), icon: "app-window",
            subtitle: e.genericName || e.comment || (e.command || []).join(" "),
            badge: e.runInTerminal ? "TTY" : "", hint: "⏎"
        }
    }

    items: {
        if (q.startsWith("=")) {
            const expr = q.substring(1)
            const a = Calc.answer(expr)
            if (!expr.trim()) return [{ key: "calc", title: "= …", subtitle: "+ - * / % ^ ( )  sqrt sin ln log  pi e  0x 0b", icon: "calculator", disabled: true }]
            return a.ok
                ? [{ key: "calc", title: "= " + a.text, subtitle: a.extra || expr, icon: "calculator", mono: true, answer: a.text, badge: "COPY", badgeTone: "hilite" }]
                : [{ key: "calc", title: "= ?", subtitle: a.extra, icon: "calculator", mono: true, disabled: true }]
        }
        if (q.startsWith(">")) {
            const cmd = q.substring(1).trim()
            return [{ key: "run", title: cmd || "type a command", subtitle: "run in a terminal that stays open", icon: "square-terminal",
                      mono: true, command: cmd, disabled: cmd === "", badge: cmd ? "RUN" : "", badgeTone: "accent" }]
        }
        if (q === "") {
            const ranked = apps.slice().sort((a, b) =>
                Launches.score(b.id) - Launches.score(a.id) || a.name.localeCompare(b.name))
            const recent = ranked.filter(e => Launches.score(e.id) > 0).slice(0, 6)
            if (!recent.length) return ranked.map(rowFor)
            const rest = ranked.filter(e => recent.indexOf(e) < 0)
            return [{ kind: "section", title: "LATELY" }].concat(recent.map(rowFor))
                .concat([{ kind: "section", title: "EVERYTHING" }]).concat(rest.map(rowFor))
        }
        const scored = []
        for (const e of apps) {
            const s = Fuzzy.best(q, [e.name, e.genericName || "", (e.keywords || []).join(" "),
                                     (e.command || []).join(" "), e.comment || "", (e.categories || []).join(" ")])
            if (s >= 0) scored.push({ e: e, s: s + Math.min(120, Launches.score(e.id) * 10) })
        }
        scored.sort((a, b) => b.s - a.s)
        return scored.slice(0, 60).map(x => rowFor(x.e))
    }

    counter: q.startsWith("=") ? "CALC" : q.startsWith(">") ? "RUN" : ""

    onActivated: (row, mods) => {
        if (row.key === "calc") {
            Riso.copy(row.answer, "=")
            Riso.close()
            return
        }
        if (row.key === "run") {
            Riso.close()
            Riso.tool("riso-launch", ["run", row.command])
            return
        }
        const e = row.entry
        Launches.record(e.id)
        Riso.close()
        if (e.runInTerminal) Riso.tool("riso-launch", ["terminal"].concat(e.command))
        else Riso.spawn(e.command, e.workingDirectory)   // not e.execute(): see Riso.spawn
    }
}
