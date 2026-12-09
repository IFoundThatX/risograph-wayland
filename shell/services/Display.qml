pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Outputs coming and going (a VM window resized, a second head), and the
// picture on the desk.
//
// Once the layout settles, the largest output's size (in device pixels) goes
// to $XDG_RUNTIME_DIR/risograph/screen for the tools, and riso-wallpaper
// renders the chosen sheet at that size (cached per theme and size, so this
// is usually just a lookup). It names the picture in
// $XDG_RUNTIME_DIR/risograph/wallpaper; each output's desk shows it, cropped
// to fill. The bars and desks follow by themselves: there is one per output.
Singleton {
    id: root

    property bool started: false
    property string last: ""

    // The picture the desks show: a file:// URL, or "" for plain paper. It
    // carries a generation, bumped on every rewrite of the name, so the same
    // path rendered anew (a theme switch redraws the same composition) is
    // read again. One property, set in one step: a desk that saw the name
    // and the generation change one after the other would take the first
    // half-change for a picture of its own.
    property string picture: ""
    property int generation: 0

    function start() {
        started = true
        settle.restart()
    }

    // An output coming or going changes the list; a mode change (a VM
    // window resized) only changes a screen's geometry, so both are read.
    readonly property string layout: Quickshell.screens.map(s =>
        s.name + ":" + s.x + "," + s.y + "," + s.width + "x" + s.height + "@" + s.devicePixelRatio).join(" ")
    onLayoutChanged: if (started) settle.restart()

    property Timer settle: Timer {
        interval: 400
        onTriggered: root.write()
    }

    function write() {
        const all = Quickshell.screens
        if (!all.length) return
        let w = 0, h = 0
        for (const s of all) {
            const r = s.devicePixelRatio || 1
            w = Math.max(w, Math.round(s.width * r))
            h = Math.max(h, Math.round(s.height * r))
        }
        const p = all[0]
        const pr = p.devicePixelRatio || 1
        const text = "RISO_SCREEN_W=" + w + "\nRISO_SCREEN_H=" + h
            + "\nRISO_PRIMARY=" + Math.round(p.width * pr) + "x" + Math.round(p.height * pr)
            + "+" + Math.round(p.x * pr) + "+" + Math.round(p.y * pr) + "\n"
        if (text === last) return
        last = text
        out.setText(text)
        redraw()
    }

    function redraw() { Riso.run(["nice", "-n", "10", Paths.tool("riso-wallpaper")]) }

    property FileView out: FileView {
        path: Paths.run + "/screen"
        atomicWrites: true
        printErrors: false
        preload: false
    }

    property WatchedFile pick: WatchedFile {
        path: Paths.run + "/wallpaper"
        onUpdated: {
            const p = text.trim()
            root.generation++
            root.picture = p !== "" ? "file://" + p + "?" + root.generation : ""
        }
    }
}
