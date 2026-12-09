import QtQuick
import qs.services
import qs.stage
import "../../notices/markup.js" as Markup

// The last 40 notices, quiet-mode ones included. Enter brings one back as a
// balloon; Delete forgets it.
ListPanel {
    id: panel
    title: "NOTICES"
    icon: "bell"
    panelWidth: 680
    removable: true
    placeholder: "search notices"
    hints: [["↑↓", "PICK"], ["⏎", "SHOW AGAIN"], ["DEL", "FORGET"], ["CTRL+DEL", "ALL"], ["ESC", "CLOSE"]]
    emptyText: "ALL QUIET"
    emptyHint: "Notices you close, and those quiet mode holds back, are kept here."
    searchKeys: r => [r.title || "", r.subtitle || "", r.body || ""]

    property double now: Date.now()

    items: Notices.history.map((n, i) => ({
        key: String(i), index: i, title: n.summary || n.app,
        body: Markup.clean(n.body).replace(/<[^>]*>/g, ""),
        subtitle: (n.app || "notice").toLowerCase() + " · " + Markup.ago(n.time, panel.now).toLowerCase()
                  + (n.body ? " · " + Markup.clean(n.body).replace(/<[^>]*>/g, "").replace(/\s+/g, " ").substring(0, 120) : ""),
        icon: n.urgency === 2 ? "triangle-alert" : n.urgency === 0 ? "info" : "bell",
        iconTone: n.urgency === 2 ? "alert" : "",
        badge: n.urgency === 2 ? "CRITICAL" : "", badgeTone: "alert"
    }))

    Component.onCompleted: Notices.seen()

    onActivated: row => {
        Notices.restore(row.index)
        Riso.close()
    }
    onRemoved: row => Notices.forget(row.index)
    onCleared: Notices.clearHistory()
}
