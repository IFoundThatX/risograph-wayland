pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// ~/.config/risograph/settings, as riso-ctl writes it (KEY=value lines).
//
// The shell never writes the file itself: changes go through riso-ctl, which
// validates them and owns their side effects (IDLE_LOCK starts or stops
// xss-lock). The new value shows at once, before riso-ctl has finished, so a
// toggle answers the key press instead of the round trip.
Singleton {
    id: root

    readonly property var defaults: ({
        MOTION: "on", AUTOTILE: "on", COMPOSITOR: "on", DND: "off",
        CLIPBOARD: "on", IDLE_LOCK: "off", MASTHEAD: "IFTX", CLOCK: "24h",
        SCALE: "auto", RENDERER: "software"
    })
    readonly property var switches: ["MOTION", "AUTOTILE", "COMPOSITOR", "DND", "CLIPBOARD", "IDLE_LOCK"]

    property var values: ({})
    readonly property bool loaded: file.ready

    readonly property bool motion: value("MOTION") === "on"
    readonly property bool autotile: value("AUTOTILE") === "on"
    readonly property bool compositor: value("COMPOSITOR") === "on"
    readonly property bool dnd: value("DND") === "on"
    readonly property bool clipboard: value("CLIPBOARD") === "on"
    readonly property bool idleLock: value("IDLE_LOCK") === "on"
    readonly property string masthead: value("MASTHEAD")
    readonly property bool clock12: value("CLOCK") === "12h"

    function value(key) {
        const v = values[key]
        return (v === undefined || v === "") ? (defaults[key] || "") : v
    }

    // A switch changed, whoever changed it (a key, a panel, riso-ctl in a
    // terminal): the OSD stamps it.
    signal switched(string key, bool isOn)

    function set(key, v) {
        const next = Object.assign({}, values)
        next[key] = v
        values = next
        queue.push([Paths.tool("riso-ctl"), "set", key, v])
        pump()
    }

    property var before: ({})
    onValuesChanged: {
        if (loaded) {
            for (const k of switches) {
                const now = value(k) === "on"
                if (before[k] !== undefined && before[k] !== now) switched(k, now)
            }
        }
        const snap = {}
        for (const k of switches) snap[k] = value(k) === "on"
        before = snap
    }

    function toggle(key) { set(key, value(key) === "on" ? "off" : "on") }

    function reload() { file.reload() }

    property var queue: []
    function pump() {
        if (writer.running || queue.length === 0) return
        writer.command = queue.shift()
        writer.running = true
    }

    // riso-ctl writes the file (and owns the side effects, such as xss-lock
    // for IDLE_LOCK); RISO_FROM_SHELL spares it the IPC ping back to us.
    property Process writer: Process {
        environment: ({ RISO_FROM_SHELL: "1" })
        stdout: SplitParser {}
        stderr: SplitParser { onRead: line => console.warn("riso-ctl:", line) }
        onExited: {
            if (root.queue.length === 0) root.file.reload()
            root.pump()
        }
    }

    property WatchedFile file: WatchedFile {
        path: Paths.conf + "/settings"
        onUpdated: root.values = pairs()
    }
}
