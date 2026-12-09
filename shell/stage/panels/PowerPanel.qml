import QtQuick
import Quickshell
import Quickshell.I3
import qs.services
import qs.stage

// The system menu. Ending the session asks first: the row turns red and
// reads SURE?, and only a second Enter does it.
ListPanel {
    id: panel
    title: "SYSTEM"
    icon: "power"
    panelWidth: 520
    placeholder: "lock, log out, reboot…"

    property string armed: ""

    readonly property var base: [
        { key: "lock", title: "Lock", subtitle: "riso-lock", icon: "lock", hint: "⏎" },
        { key: "logout", title: "Log out", subtitle: "leave i3", icon: "log-out", sure: true },
        { key: "suspend", title: "Suspend", subtitle: "systemctl suspend", icon: "moon" },
        { key: "reboot", title: "Reboot", subtitle: "systemctl reboot", icon: "rotate-ccw", sure: true },
        { key: "poweroff", title: "Power off", subtitle: "systemctl poweroff", icon: "power", sure: true },
        { key: "restart", title: "Restart the shell", subtitle: "bar, notices, panels: a fresh process", icon: "refresh-cw" }
    ]

    items: base.map(r => Object.assign({}, r, r.key === armed
        ? { badge: "SURE? ⏎", badgeTone: "alert", iconTone: "alert" }
        : r.sure ? { badge: "ASKS", badgeTone: "" } : {}))

    onSelected: row => { if (row.key !== armed) armed = "" }

    onActivated: row => {
        if (row.sure && armed !== row.key) {
            armed = row.key
            return
        }
        Riso.close()
        switch (row.key) {
        case "lock": Riso.runAfter([Paths.tool("riso-lock")], 250); break
        case "logout": I3.dispatch("exit"); break
        case "suspend": Riso.runAfter([Paths.tool("riso-lock"), "--suspend"], 250); break
        case "reboot": Riso.run(["systemctl", "reboot"]); break
        case "poweroff": Riso.run(["systemctl", "poweroff"]); break
        case "restart": Riso.quit(true); break
        }
    }
}
