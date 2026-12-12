pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The design system of the writeups site (writeups-jekyll), for the shell.
// Colours come from themes/<name>.theme, the same files bin/riso renders sway
// and foot from; the rest is the site's scale: one hard shadow per raised
// thing (2 / 4 / 6 px, down-right, in the line colour), 2px ink borders,
// cyan for focus, Space Grotesk / Inter / JetBrains Mono.
Singleton {
    id: root

    readonly property bool dark: Settings.theme !== "light"

    // ── Palette (dark values until the file loads: no flash at start) ─────
    property var palette: ({
        BG: "#191714", CARD: "#24211E", MUTED: "#2F2B28", ACCENT: "#34302D",
        FG: "#E8E3D8", MUTED_FG: "#AEA798", LINE: "#696259", INK: "#1E1915",
        PAPER: "#F2EEE3", RED: "#F55E47", CYAN: "#39BCD0", YELLOW: "#F3C63F",
        VIOLET: "#8D52E0", GREEN: "#2EB860", ON_RED: "#191714",
        TERM: "#101014", CODE: "#09090B"
    })

    readonly property color bg: palette.BG
    readonly property color card: palette.CARD
    readonly property color muted: palette.MUTED
    readonly property color accent: palette.ACCENT
    readonly property color fg: palette.FG
    readonly property color mutedFg: palette.MUTED_FG
    readonly property color line: palette.LINE
    readonly property color ink: palette.INK
    readonly property color paper: palette.PAPER
    readonly property color red: palette.RED
    readonly property color cyan: palette.CYAN
    readonly property color yellow: palette.YELLOW
    readonly property color violet: palette.VIOLET
    readonly property color green: palette.GREEN
    // Not "onRed": QML reads a name like that as a signal handler, and the
    // colour came out black.
    readonly property color redInk: palette.ON_RED
    readonly property color term: palette.TERM
    readonly property color code: palette.CODE

    // Constant across themes, as on the site: terminal bars and their text,
    // the difficulty stamps (_data/difficulty.yml), the platform dots.
    readonly property color termText: "#A1A1AA"
    readonly property color termTitle: "#D4D4D8"
    readonly property color termDim: "#52525B"
    readonly property color dotRed: "#F55E47"
    readonly property color dotYellow: "#F3C63F"
    readonly property color dotCyan: "#39BCD0"
    readonly property color stampInk: "#16130F"

    function levelColor(level: string): color {
        switch (level) {
        case "easy": return "#17A8C4";
        case "medium": return "#FFCF3F";
        case "hard": return "#E8412C";
        case "insane": return "#8D52E0";
        }
        return card;
    }
    function levelText(level: string): color {
        return level === "insane" ? "#FFFFFF" : (level ? stampInk : fg);
    }
    function platformColor(platform: string): color {
        switch (platform) {
        case "htb": return "#9FEF00";
        case "thm": return "#C11414";
        case "pg": return "#3B82F6";
        case "ctf": return "#A855F7";
        }
        return mutedFg;
    }
    function platformName(platform: string): string {
        switch (platform) {
        case "htb": return "Hack The Box";
        case "thm": return "TryHackMe";
        case "pg": return "Proving Grounds";
        case "ctf": return "CTF";
        }
        return "";
    }

    // ── Type ──────────────────────────────────────────────────────────────
    readonly property string display: "Space Grotesk"
    readonly property string sans: "Inter Variable"
    readonly property string mono: "JetBrains Mono"
    readonly property string icons: "lucide"

    // ── Shape ─────────────────────────────────────────────────────────────
    // The bar: the desk, the panels and the notices start under it.
    readonly property int barHeight: 48
    // One measure for the space around things: the bar's ends, the windows'
    // gaps (sway's gaps inner 16, outer 0) and the notices keep `edge` from
    // the screen's edges; raised things sit `gutter` apart, face to face
    // (the shadow is not counted); panels and cards pad their content by
    // `pad`, from the inside of their border.
    readonly property int edge: 16
    readonly property int gutter: 16
    readonly property int pad: 20
    readonly property int radius: 6          // --radius, 0.35rem
    readonly property int radiusSmall: 3     // stamps, keycaps
    readonly property int radiusTile: 4      // icon tiles, tabs
    readonly property int border: 2
    readonly property int borderLarge: 3
    readonly property int elevSmall: 2
    readonly property int elevMedium: 4
    readonly property int elevLarge: 6
    readonly property real tilt: 1.4         // .rotate-slight

    // ── Motion: the site's timings, or none ───────────────────────────────
    readonly property bool motion: Settings.motion
    readonly property int fast: motion ? 150 : 0
    readonly property int pop: motion ? 400 : 0
    // cubic-bezier(0.34, 1.56, 0.64, 1): the site's pop-in overshoot
    readonly property var popCurve: [0.34, 1.56, 0.64, 1, 1, 1]

    // ── Loading ───────────────────────────────────────────────────────────
    function parse(text: string): bool {
        const p = Object.assign({}, palette);
        let found = 0;
        for (const raw of text.split("\n")) {
            const line = raw.trim();
            const m = line.match(/^([A-Z_]+)=(#[0-9A-Fa-f]{6})$/);
            if (!m || !(m[1] in p)) continue;
            p[m[1]] = m[2];
            found++;
        }
        if (found < 10) return false;
        palette = p;
        return true;
    }

    function load(): void {
        // A theme of your own in ~/.config/risograph/themes wins.
        if (!parse(userFile.text())) parse(dataFile.text());
    }

    FileView {
        id: userFile
        path: Paths.config + "/themes/" + Settings.theme + ".theme"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.load()
        onLoadFailed: root.load()
    }
    FileView {
        id: dataFile
        path: Paths.data + "/themes/" + Settings.theme + ".theme"
        printErrors: false
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.load()
        onLoadFailed: root.load()
    }

    Component.onCompleted: load()
}
