pragma Singleton
import QtQuick
import Quickshell

// The active palette: the role snapshot riso-theme writes after rendering
// every app (~/.config/risograph/active), so the shell wears exactly what sway,
// foot, kitty and GTK were given. A theme switch re-inks the shell in place: every
// role eases to its new colour instead of jumping.
//
// `preview` lays another theme's roles over the snapshot while the theme
// picker browses, so the whole shell shows a theme before it is applied.
Singleton {
    id: root

    property var roles: ({})
    property var preview: null
    property int serial: 0              // bumps when the applied theme changes

    readonly property string theme: pick("THEME", "riso-dark")
    readonly property string name: pick("NAME", "Risograph Dark")
    readonly property bool dark: pick("VARIANT", "dark") !== "light"

    // ---- roles (see riso_derive in scripts/riso-lib) ----
    // Each role eases from the colour it had to the one it is going to. One
    // animation drives them all (t, 0 to 1): no Behavior per role. Behaviors
    // in a singleton also crash Qt 6.8/6.9 when it is created mid-build.
    readonly property color bg: shade("BG", "#16130F")
    readonly property color surface: shade("SURFACE", "#26221E")
    readonly property color surfaceAlt: shade("SURFACE_ALT", "#34302C")
    readonly property color line: shade("LINE", "#6A6760")
    readonly property color shadow: shade("SHADOW", "#6A6760")
    readonly property color fg: shade("FG", "#EBE6DB")
    readonly property color fgDim: shade("FG_DIM", "#A9A49B")
    readonly property color accent: shade("ACCENT", "#17A8C4")
    readonly property color alert: shade("ALERT", "#E8412C")
    readonly property color hilite: shade("HILITE", "#FFCF3F")
    readonly property color extra: shade("EXTRA", "#8D52E0")
    readonly property color green: shade("GREEN", "#2EB860")
    readonly property color onAccent: shade("ON_ACCENT", "#16130F")
    readonly property color onAlert: shade("ON_ALERT", "#16130F")
    readonly property color onHilite: shade("ON_HILITE", "#16130F")
    readonly property color onExtra: shade("ON_EXTRA", "#FFFFFF")
    readonly property color ink: shade("INK", "#16130F")
    readonly property color paper: shade("PAPER", "#F4EFE3")

    readonly property var roleProps: ({
        BG: "bg", SURFACE: "surface", SURFACE_ALT: "surfaceAlt", LINE: "line",
        SHADOW: "shadow", FG: "fg", FG_DIM: "fgDim", ACCENT: "accent",
        ALERT: "alert", HILITE: "hilite", EXTRA: "extra", GREEN: "green",
        ON_ACCENT: "onAccent", ON_ALERT: "onAlert", ON_HILITE: "onHilite",
        ON_EXTRA: "onExtra", INK: "ink", PAPER: "paper"
    })

    property var from: ({})             // role -> "#rrggbb" where the fade began
    property real t: 1

    property NumberAnimation fade: NumberAnimation {
        target: root
        property: "t"
        from: 0
        to: 1
        duration: Motion.slow
        easing.type: Easing.OutCubic
    }

    function shade(role, fallback) {
        const to = hex(role, fallback)
        const a = root.from[role]
        if (root.t >= 1 || !a) return to
        return blend(a, to, root.t)
    }

    function channels(h) {
        return [parseInt(h.substring(1, 3), 16) / 255, parseInt(h.substring(3, 5), 16) / 255,
                parseInt(h.substring(5, 7), 16) / 255]
    }

    function blend(a, b, k) {
        const x = channels(a), y = channels(b)
        return Qt.rgba(x[0] + (y[0] - x[0]) * k, x[1] + (y[1] - x[1]) * k, x[2] + (y[2] - x[2]) * k, 1)
    }

    // Change what the roles are (apply), fading from what is on screen now,
    // mid-fade included.
    function restyle(apply) {
        const snap = {}
        for (const r of Object.keys(roleProps)) {
            const c = root[roleProps[r]]
            snap[r] = "#" + [c.r, c.g, c.b].map(v => ("0" + Math.round(v * 255).toString(16)).slice(-2)).join("")
        }
        apply()
        root.from = snap
        root.t = 0
        fade.restart()
    }

    // The theme picker lays a theme over the shell while it browses.
    function setPreview(p) {
        if (p === root.preview) return
        restyle(() => { root.preview = p })
    }

    // ---- type, as on the site ----
    readonly property string display: "Space Grotesk"
    readonly property string body: "Inter"
    readonly property string mono: "JetBrains Mono"

    // ---- textures ----
    // The site's paper grain (an feTurbulence tile at 5%, inverted at 3.5% on
    // dark), rendered once by riso-theme into the cache.
    readonly property string grain: Paths.url(Paths.cache + "/grain-" + (dark ? "light" : "dark") + ".png")
    readonly property real grainOpacity: dark ? 0.035 : 0.05

    // A halftone tile: one dot on a square cell, as the site's .halftone
    // (1.4px on 10px). Built from the role's final value, not the animated
    // colour, so a theme switch decodes each tile once, not every frame.
    function dots(role, alpha, radius, step) {
        const s = step || 10
        const r = radius || 1.4
        return "data:image/svg+xml;utf8," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' width='" + s + "' height='" + s + "'>"
            + "<circle cx='" + (s / 2) + "' cy='" + (s / 2) + "' r='" + r + "' fill='"
            + target(role) + "' fill-opacity='" + (alpha === undefined ? 0.5 : alpha) + "'/></svg>")
    }

    // The final (not animated) value of a role, as #RRGGBB.
    function target(role) {
        const fallback = { BG: "#16130F", SURFACE: "#26221E", LINE: "#6A6760", FG: "#EBE6DB",
                           FG_DIM: "#A9A49B", ACCENT: "#17A8C4", ALERT: "#E8412C",
                           HILITE: "#FFCF3F", EXTRA: "#8D52E0", GREEN: "#2EB860",
                           INK: "#16130F", PAPER: "#F4EFE3" }
        return hex(role, fallback[role] || "#808080")
    }

    function pick(key, fallback) {
        const src = preview || roles
        const v = src[key]
        return (v === undefined || v === "") ? fallback : v
    }

    function hex(key, fallback) {
        const v = pick(key, fallback)
        return /^#[0-9A-Fa-f]{6}$/.test(v) ? v : fallback
    }

    // A colour with alpha, for scrims and soft fills.
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // Mix two colours (t = 0 gives a, 1 gives b).
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)
    }

    function reload() { snapshot.reload() }

    property WatchedFile snapshot: WatchedFile {
        path: Paths.conf + "/active"
        onUpdated: {
            const next = pairs()
            const before = root.roles.THEME
            if (before === undefined) {
                root.roles = next               // the first reading: no fade
            } else {
                root.restyle(() => { root.roles = next })
                root.serial++
            }
        }
    }
}
