.pragma library

// Notification bodies may carry markup (the server says it supports it, as
// most clients expect). Only b, i, u and line breaks survive: an <img> could
// make the shell load a file or a URL a stranger chose, and a link has
// nowhere to go from a balloon.
function clean(text) {
    return String(text || "").replace(/<(\/?)([a-zA-Z]+)[^>]*>/g, function (m, close, tag) {
        tag = tag.toLowerCase()
        if (tag === "b" || tag === "i" || tag === "u") return "<" + close + tag + ">"
        if (tag === "br") return "<br>"
        return ""
    })
}

// "now", "4m", "2h", "3d": how long ago, as a stamp would print it.
function ago(then, now) {
    var s = Math.max(0, Math.round((now - then) / 1000))
    if (s < 60) return "NOW"
    if (s < 3600) return Math.floor(s / 60) + "M"
    if (s < 86400) return Math.floor(s / 3600) + "H"
    return Math.floor(s / 86400) + "D"
}
