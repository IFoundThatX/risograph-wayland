.pragma library

// A theme's roles from its eight tokens: riso_derive (scripts/riso-lib) in
// JavaScript, so the theme picker can lay a theme over the whole shell
// before it is applied. Keep the two in step: riso-theme renders the apps
// from the awk version, the preview shows this one.

function hv(c) { return "0123456789ABCDEF".indexOf(c.toUpperCase()) }
function split3(h) {
    h = h.replace(/^#/, "")
    return [hv(h[0]) * 16 + hv(h[1]), hv(h[2]) * 16 + hv(h[3]), hv(h[4]) * 16 + hv(h[5])]
}
function hex2(n) { var s = Math.floor(n + 0.5).toString(16).toUpperCase(); return s.length < 2 ? "0" + s : s }
function mix(x, y, t) {
    var a = split3(x), b = split3(y)
    return "#" + hex2(a[0] + (b[0] - a[0]) * t) + hex2(a[1] + (b[1] - a[1]) * t) + hex2(a[2] + (b[2] - a[2]) * t)
}
function lum(x) { var a = split3(x); return (0.2126 * a[0] + 0.7152 * a[1] + 0.0722 * a[2]) / 255 }

// theme.conf (KEY=value / KEY="value") into an object, with riso-lib's defaults.
function parseConf(text) {
    var t = {
        NAME: "", VARIANT: "dark", WALLPAPER: "halftone", GREEN: "",
        PAPER: "#F4EFE3", CARD: "#FBF8F0", INK: "#16130F", MUTED: "#5A544A",
        RED: "#E8412C", CYAN: "#17A8C4", YELLOW: "#FFCF3F", VIOLET: "#8D52E0"
    }
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        var m = /^\s*([A-Z_][A-Z0-9_]*)=("([^"]*)"|'([^']*)'|(\S*))\s*$/.exec(lines[i])
        if (!m) continue
        t[m[1]] = m[3] !== undefined ? m[3] : m[4] !== undefined ? m[4] : (m[5] || "")
    }
    return t
}

function roles(t) {
    var ink = t.INK, paper = t.PAPER, card = t.CARD, muted = t.MUTED
    var dark = t.VARIANT === "dark"
    var green = t.GREEN || (dark ? "#2EB860" : "#1F8F4E")
    var bg, surface, alt, line, fg, dim
    if (dark) {
        bg = ink
        surface = lum(card) < 0.3 ? card : mix(ink, paper, 0.07)
        alt = mix(surface, paper, 0.07)
        line = mix(ink, paper, 0.38)
        fg = mix(paper, ink, 0.04)
        dim = mix(ink, paper, 0.66)
    } else {
        bg = paper; surface = card
        alt = mix(paper, ink, 0.06)
        line = ink; fg = ink; dim = muted
    }
    return {
        NAME: t.NAME, VARIANT: t.VARIANT,
        BG: bg, SURFACE: surface, SURFACE_ALT: alt, LINE: line, BORDER: line, SHADOW: line,
        FG: fg, FG_DIM: dim, ACCENT: t.CYAN, ALERT: t.RED, HILITE: t.YELLOW,
        EXTRA: t.VIOLET, GREEN: green, ON_ACCENT: ink, ON_ALERT: ink, ON_HILITE: ink,
        ON_EXTRA: "#FFFFFF", INK: ink, PAPER: paper, CARD: card, MUTED: muted
    }
}
