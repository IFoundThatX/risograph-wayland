pragma Singleton

import QtQuick
import Quickshell

// The design system of the writeups site (writeups-jekyll), for the shell.
// Colours come from themes/<name>.theme, the same files bin/riso renders sway
// and foot from; the rest is the site's scale: one hard shadow per raised
// thing (2 / 4 / 6 px, down-right, in the line colour), 2px ink borders,
// cyan for focus, Space Grotesk / Inter / JetBrains Mono.
Singleton {
    id: root

    readonly property bool dark: Settings.theme !== "light"

    // ── Palette (dark values until the file loads: no flash at start) ─────
    // Every key bin/riso's THEME_KEYS names, used here or not: a file must
    // have them all, as riso asks.
    readonly property var defaults: ({
        BG: "#191714", CARD: "#24211E", MUTED: "#2F2B28", ACCENT: "#34302D",
        FG: "#E8E3D8", MUTED_FG: "#AEA798", LINE: "#696259", INK: "#1E1915",
        PAPER: "#F2EEE3", RED: "#F55E47", CYAN: "#39BCD0", YELLOW: "#F3C63F",
        VIOLET: "#8D52E0", GREEN: "#2EB860", ON_RED: "#191714",
        TERM: "#101014", CODE: "#09090B"
    })
    property var palette: defaults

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
    // Not "onRed": QML reads a name like that as a signal handler, and the
    // colour came out black.
    readonly property color redInk: palette.ON_RED
    readonly property color term: palette.TERM

    // Constant across themes, as on the site: terminal bars and their text,
    // the difficulty stamps (_data/difficulty.yml), the platform dots.
    readonly property color termText: "#A1A1AA"
    readonly property color termDim: "#52525B"
    readonly property color dotRed: "#F55E47"
    readonly property color dotYellow: "#F3C63F"
    readonly property color dotCyan: "#39BCD0"
    readonly property color stampInk: "#16130F"

    // A colour at opacity a. Plain JS, so it does not wait on Qt.alpha().
    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    // A colour at half strength on a card, solid: what lies under it, such as
    // the shadow of a raised thing, does not show through.
    function faint(c: color): color {
        return Qt.rgba((c.r + card.r) / 2, (c.g + card.g) / 2, (c.b + card.b) / 2, 1);
    }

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
    // The fonts' own bold. From 700 on Qt thickens a variable font once more
    // on top of it: the letters smear and crowd. One step below, it does not.
    readonly property int bold: 699
    // Five sizes, each with its work. Only what is set like a poster (the
    // desk's card, the lock, the owned stamp) has sizes of its own.
    readonly property int sizeTiny: 10       // keycaps, the kind of a row
    readonly property int sizeSmall: 12      // labels, stamps, second lines
    readonly property int sizeText: 14       // what is read, typed or pressed
    readonly property int sizeTitle: 16      // names, the clock
    readonly property int sizeLarge: 24      // the word of a message

    // ── Space ─────────────────────────────────────────────────────────────
    // One scale for every gap, margin and padding, counted from what is seen:
    // from the letters (ui/Label.qml) and from the inside of a frame. The
    // shadow of a raised thing is not counted. verify/spacing.py holds the
    // shell to it.
    readonly property int hair: 2            // a line and its underline
    readonly property int tight: 4           // inside a keycap or a stamp
    readonly property int near: 8            // an icon and its word
    readonly property int apart: 12          // inside a button; a line and the next
    readonly property int gutter: 16         // raised things side by side
    readonly property int pad: 20            // inside a panel or a card
    // The bar's ends, the windows' gaps (sway's gaps inner 16, outer 0), the
    // panels and the notices keep `edge` from the edges of the screen.
    readonly property int edge: 16

    // ── Shape ─────────────────────────────────────────────────────────────
    // The bar: the desk, the panels and the notices start under it.
    readonly property int barHeight: 48
    // Two heights for all that is pressed or typed in. Odd, as the letters
    // and the icons in them are, so those stand in the middle to the pixel.
    readonly property int control: 41        // fields, buttons
    readonly property int controlSmall: 31   // the bar's chips, choices, small buttons
    // The panels share one width, four columns a gutter apart: what opens
    // after another stands in the same frame.
    readonly property int column: 168
    readonly property int radius: 6          // --radius, 0.35rem
    readonly property int radiusSmall: 3     // stamps, keycaps
    readonly property int radiusTile: 4      // icon tiles, tabs
    readonly property int border: 2
    readonly property int borderLarge: 3
    readonly property int elevSmall: 2
    readonly property int elevMedium: 4
    readonly property int elevLarge: 6
    readonly property real tilt: 1.4         // .rotate-slight

    // How wide n of those columns are, with the gutters between them.
    function span(n: real): real {
        return n * column + (n - 1) * gutter;
    }

    // ── Motion: the site's timings, or none ───────────────────────────────
    readonly property bool motion: Settings.motion
    readonly property int fast: motion ? 150 : 0
    readonly property int pop: motion ? 400 : 0
    // cubic-bezier(0.34, 1.56, 0.64, 1): the site's pop-in overshoot
    readonly property var popCurve: [0.34, 1.56, 0.64, 1, 1, 1]

    // ── Loading ───────────────────────────────────────────────────────────
    // A file is taken whole or not at all, by bin/riso's load_theme rules:
    // a key it knows with anything but #RRGGBB, or one missing, and riso
    // will not paint sway and foot with it, so the shell must not either.
    // Comments, blank lines and other keys are skipped. The palette, or
    // null for a file that is not taken; the looks panel reads its swatches
    // with it too.
    function paletteOf(text: string): var {
        const p = {};
        for (const line of text.split("\n")) {
            const eq = line.indexOf("=");
            const key = eq < 0 ? line : line.slice(0, eq);
            if (!/^[A-Z_]+$/.test(key) || !(key in defaults)) continue;
            const value = eq < 0 ? "" : line.slice(eq + 1);
            if (!/^#[0-9A-Fa-f]{6}$/.test(value)) return null;
            p[key] = value;
        }
        for (const key in defaults)
            if (!(key in p)) return null;
        return p;
    }
    function parse(text: string): bool {
        const p = paletteOf(text);
        if (!p) return false;
        palette = p;
        return true;
    }

    function load(): void {
        // A theme of your own in ~/.config/risograph/themes wins.
        if (!parse(userFile.text())) parse(dataFile.text());
    }

    StateFile {
        id: userFile
        path: Paths.config + "/themes/" + Settings.theme + ".theme"
        onRead: root.load()
    }
    StateFile {
        id: dataFile
        path: Paths.data + "/themes/" + Settings.theme + ".theme"
        onRead: root.load()
    }
}
