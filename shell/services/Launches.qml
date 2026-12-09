pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What you launch, and how lately: the launcher puts frequent and recent
// apps first (frecency). Kept in ~/.local/state/risograph/launches.json.
Singleton {
    id: root

    property var counts: ({})           // id -> { n, last }

    function score(id) {
        const e = counts[id]
        if (!e) return 0
        const hours = (Date.now() - e.last) / 3600000
        const weight = hours < 4 ? 4 : hours < 24 ? 2 : hours < 168 ? 1 : 0.5
        return e.n * weight
    }

    function record(id) {
        if (!id) return
        const next = Object.assign({}, counts)
        const e = next[id] || { n: 0, last: 0 }
        next[id] = { n: Math.min(e.n + 1, 999), last: Date.now() }
        // forget what has not been launched in three months
        const cutoff = Date.now() - 90 * 24 * 3600000
        for (const k of Object.keys(next)) if (next[k].last < cutoff) delete next[k]
        counts = next
        save.restart()
    }

    property Timer save: Timer {
        interval: 1500
        onTriggered: store.setText(JSON.stringify(root.counts) + "\n")
    }

    property FileView store: FileView {
        path: Paths.state + "/launches.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const v = JSON.parse(this.text())
                if (v && typeof v === "object") root.counts = v
            } catch (e) {}
        }
    }
}
