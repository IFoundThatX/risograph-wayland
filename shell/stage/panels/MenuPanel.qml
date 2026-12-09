import QtQuick
import qs.services
import qs.stage

// The main menu: every other panel, with what it holds right now.
ListPanel {
    title: "MENU"
    icon: "layout-grid"
    panelWidth: 600
    placeholder: "where to?"
    hints: [["↑↓", "PICK"], ["⏎", "OPEN"], ["ESC", "CLOSE"]]

    items: [
        { key: "launcher", title: "Apps", subtitle: "launch anything installed", icon: "app-window", keys: ["SUPER", "SPACE"] },
        { key: "windows", title: "Windows", subtitle: "jump to an open window", icon: "layers", keys: ["SUPER", "TAB"] },
        { key: "target", title: "Target", icon: "crosshair", keys: ["SUPER", "ALT", "T"],
          subtitle: Target.active ? Target.address + (Target.name ? "  " + Target.name : "") : "none set",
          badge: Target.active ? "SET" : "", badgeTone: "alert" },
        { key: "clip", title: "Clipboard", icon: "clipboard-list", keys: ["SUPER", "V"],
          subtitle: Settings.clipboard ? Clip.items.length + " kept in memory" : "history off" },
        { key: "history", title: "Notices", icon: "bell", keys: ["SUPER", "CTRL", "ALT", ","],
          subtitle: Notices.history.length + " in history" + (Notices.quiet ? ", " + Notices.quiet + " held quietly" : ""),
          badge: Notices.quiet ? String(Notices.quiet) : "", badgeTone: "hilite" },
        { key: "capture", title: "Capture", subtitle: "region, window or display", icon: "camera", keys: ["SUPER", "CTRL", "C"] },
        { key: "theme", title: "Theme", subtitle: Theme.name, icon: "palette", keys: ["SUPER", "SHIFT", "CTRL", "SPC"] },
        { key: "wallpaper", title: "Background", subtitle: "compositions and your own images", icon: "image", keys: ["SUPER", "CTRL", "SPACE"] },
        { key: "toggles", title: "Toggles", icon: "sliders-horizontal", keys: ["SUPER", "CTRL", "O"],
          subtitle: "quiet " + (Settings.dnd ? "on" : "off") + " · tiling " + (Settings.autotile ? "on" : "off")
                    + " · motion " + (Settings.motion ? "on" : "off") },
        { key: "keys", title: "Keys", subtitle: "every binding, from the sway config", icon: "keyboard", keys: ["SUPER", "K"] },
        { key: "power", title: "System", subtitle: "lock, log out, suspend, reboot, power off", icon: "power", keys: ["SUPER", "ESC"] }
    ]

    onActivated: row => Riso.open(row.key, "")
}
