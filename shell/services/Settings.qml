pragma Singleton

import QtQuick
import Quickshell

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
    readonly property bool shadows: values.SHADOWS !== "off"
    readonly property bool motion: values.MOTION !== "off"
    readonly property bool deskCard: values.DESK_CARD !== "off"
    readonly property bool dnd: values.DND === "on"
    readonly property bool idleLock: values.IDLE_LOCK === "on"
    readonly property int idleMinutes: parseInt(values.IDLE_MINUTES)
    readonly property string termTheme: values.TERM_THEME === "match" ? "match" : "dark"

    function get(key: string): string {
        return values[key] !== undefined ? values[key] : "";
    }

    // Whether riso set would take it. The keys that are not here have two
    // values, and what is neither already reads as the default.
    function fits(key: string, value: string): bool {
        switch (key) {
        case "MASTHEAD": return Array.from(value).length <= 24;
        case "IDLE_MINUTES": return /^[0-9]{1,9}$/.test(value) && parseInt(value) >= 1 && parseInt(value) <= 240;
        case "CASES": case "SHOTS": case "VIDEOS": return /^(\/|~\/|~$)/.test(value);
        }
        return true;
    }

    function parse(text: string): void {
        const v = Object.assign({}, defaults);
        for (const line of text.split("\n")) {
            const eq = line.indexOf("=");
            if (eq < 1 || line.startsWith("#")) continue;
            // As riso reads it: KEY= with no space before, the last one
            // wins, and an empty or a wrong one is the default.
            const key = line.slice(0, eq);
            if (!(key in defaults)) continue;
            const value = line.slice(eq + 1).trim();
            v[key] = value !== "" && fits(key, value) ? value : defaults[key];
        }
        values = v;
    }

    StateFile {
        path: Paths.config + "/settings"
        onRead: text => root.parse(text)
    }
}
