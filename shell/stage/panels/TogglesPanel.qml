import QtQuick
import qs.services
import qs.stage

// The switches. Enter flips one and the panel stays, so several can go in a
// row; each flip is stamped on the OSD too.
ListPanel {
    id: panel
    title: "TOGGLES"
    icon: "sliders-horizontal"
    panelWidth: 560
    placeholder: "quiet, tiling, motion…"
    hints: [["↑↓", "PICK"], ["⏎", "FLIP"], ["ESC", "DONE"]]

    readonly property var about: ({
        DND: ["Quiet mode", "notices go straight to the history; critical ones still show", "bell-off"],
        AUTOTILE: ["Dynamic tiling", "each new window halves the focused one along its longer side", "layout-grid"],
        IDLE_LOCK: ["Idle lock", "lock after 10 minutes idle (xss-lock)", "lock"],
        COMPOSITOR: ["Compositor", "picom: hard ink shadows and see-through panels", "layers"],
        MOTION: ["Motion", "every animation in the shell; off means no frames at all", "sparkles"],
        CLIPBOARD: ["Clipboard history", "kept in memory, never on disk", "clipboard"]
    })

    items: Settings.switches.map(k => ({
        key: k, title: about[k][0], subtitle: about[k][1], icon: about[k][2],
        badge: Settings.value(k) === "on" ? "ON" : "OFF", badgeTone: Settings.value(k) === "on" ? "ok" : ""
    })).concat([{
        key: "BAR", title: "Bar", subtitle: "show or hide it (SUPER+SHIFT+SPACE)", icon: "app-window",
        badge: Riso.barVisible ? "ON" : "OFF", badgeTone: Riso.barVisible ? "ok" : ""
    }])

    onActivated: row => {
        if (row.key === "BAR") Riso.command("bar")
        else Settings.toggle(row.key)
    }
}
