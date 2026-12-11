pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ~/.config/risograph/settings, read live. The shell never writes it: every
// change goes through `riso set`, which checks the value and updates sway,
// foot and GTK too.
Singleton {
    id: root

    readonly property var defaults: ({
        THEME: "dark",
        WALLPAPER_DARK: "duel",
        WALLPAPER_LIGHT: "lake-suwa",
        MASTHEAD: "IFoundThatX",
        TITLEBARS: "on",
        SHADOWS: "on",
        MOTION: "on",
        DESK_CARD: "on",
        DND: "off",
        IDLE_LOCK: "off",
        IDLE_MINUTES: "10",
        FONT_SIZE: "12",
        TERM_THEME: "dark",
        CASES: "~/ctf",
        SHOTS: "~/Pictures/Screenshots",
        VIDEOS: "~/Videos"
    })
    property var values: defaults

    readonly property string theme: values.THEME === "light" ? "light" : "dark"
    readonly property string wallpaper: theme === "light" ? values.WALLPAPER_LIGHT : values.WALLPAPER_DARK
    readonly property string defaultWallpaper: theme === "light" ? defaults.WALLPAPER_LIGHT : defaults.WALLPAPER_DARK
    readonly property string masthead: values.MASTHEAD
    readonly property bool titlebars: values.TITLEBARS !== "off"
    readonly property bool shadows: values.SHADOWS !== "off"
    readonly property bool motion: values.MOTION !== "off"
    readonly property bool deskCard: values.DESK_CARD !== "off"
    readonly property bool dnd: values.DND === "on"
    readonly property bool idleLock: values.IDLE_LOCK === "on"
    readonly property int idleMinutes: Math.max(1, parseInt(values.IDLE_MINUTES) || 10)
    readonly property string termTheme: values.TERM_THEME === "match" ? "match" : "dark"

    function get(key: string): string {
        return values[key] !== undefined ? values[key] : "";
    }

    // riso set KEY VALUE (or toggle); the file watcher brings the result back.
    function set(key: string, value: string): void {
        Quickshell.execDetached([Paths.riso, "set", key, value]);
    }

    function parse(text: string): void {
        const v = Object.assign({}, defaults);
        for (const line of text.split("\n")) {
            const eq = line.indexOf("=");
            if (eq < 1 || line.startsWith("#")) continue;
            const key = line.slice(0, eq).trim();
            const val = line.slice(eq + 1).trim();
            if (key in defaults && val !== "") v[key] = val;
        }
        values = v;
    }

    FileView {
        id: file
        path: Paths.config + "/settings"
        watchChanges: true
        printErrors: false
        blockLoading: true
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: root.parse("")
    }

    Component.onCompleted: parse(file.text())
}
