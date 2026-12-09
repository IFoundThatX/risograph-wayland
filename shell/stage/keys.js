.pragma library

// The key sheet, read from ~/.config/i3/keybindings itself, so it can never
// drift from the keys. Conventions in that file:
//
//   # ---- section ----        starts a section
//   #: what the next key does  describes the bindsym that follows
//
// A binding without a description is listed by its command.

var MODS = {
    "$mod": "SUPER", "Mod4": "SUPER", "Mod1": "ALT", "Control": "CTRL", "Ctrl": "CTRL",
    "Shift": "SHIFT", "Mod5": "ALTGR"
}
var NAMES = {
    "Return": "⏎", "space": "SPACE", "Escape": "ESC", "grave": "`", "comma": ",",
    "period": ".", "minus": "-", "equal": "=", "semicolon": ";", "Tab": "TAB",
    "Left": "←", "Right": "→", "Up": "↑", "Down": "↓",
    "Print": "PRINT", "button4": "SCROLL ↑", "button5": "SCROLL ↓",
    "XF86AudioRaiseVolume": "VOL+", "XF86AudioLowerVolume": "VOL-", "XF86AudioMute": "MUTE",
    "XF86MonBrightnessUp": "BRI+", "XF86MonBrightnessDown": "BRI-",
    "XF86AudioPlay": "PLAY", "XF86AudioNext": "NEXT", "XF86AudioPrev": "PREV"
}

function caps(combo) {
    return combo.split("+").map(function (k) {
        if (MODS[k]) return MODS[k]
        if (NAMES[k]) return NAMES[k]
        return k.length === 1 ? k.toUpperCase() : k.toUpperCase()
    })
}

function parse(text) {
    var rows = [], section = "", desc = "", mode = ""
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i].trim()
        var m = /^#\s*-{2,}\s*(.+?)\s*-{2,}\s*$/.exec(l)
        if (m) { section = m[1].toUpperCase(); desc = ""; continue }
        m = /^#:\s*(.+)$/.exec(l)
        if (m) { desc = m[1]; continue }
        m = /^mode\s+"([^"]+)"\s*\{/.exec(l)
        if (m) { mode = m[1]; continue }
        if (l === "}") { mode = ""; continue }
        m = /^bindsym\s+((?:--\S+\s+)*)(\S+)\s+(.+)$/.exec(l)
        if (!m) { if (l && l.charAt(0) !== "#") desc = ""; continue }
        if (mode && !desc) continue
        rows.push({
            section: mode ? mode + " MODE" : section || "KEYS",
            keys: caps(m[2]),
            what: desc || m[3].replace(/^exec\s+(--no-startup-id\s+)?/, "").replace(/\$riso\//g, ""),
            command: m[3]
        })
        desc = ""
    }
    return rows
}
