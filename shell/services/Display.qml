pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Monitors coming and going (a VM window resized, xrandr, a second head).
// Once the layout settles: the screen geometry goes to
// $XDG_RUNTIME_DIR/risograph/screen for the tools (riso-wallpaper renders the
// wallpaper at this size), and the wallpaper is redrawn. The bars follow by
// themselves: there is one per screen.
Singleton {
    id: root

    property bool started: false
    property string last: ""

    function start() {
        started = true
        settle.restart()
    }

    property Connections screens: Connections {
        target: Quickshell
        function onScreensChanged() { if (root.started) root.settle.restart() }
    }

    property Timer settle: Timer {
        interval: 400
        onTriggered: root.write()
    }

    function write() {
        const all = Quickshell.screens
        if (!all.length) return
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        for (const s of all) {
            const r = s.devicePixelRatio || 1
            x0 = Math.min(x0, s.x * r)
            y0 = Math.min(y0, s.y * r)
            x1 = Math.max(x1, (s.x + s.width) * r)
            y1 = Math.max(y1, (s.y + s.height) * r)
        }
        const p = all[0]
        const pr = p.devicePixelRatio || 1
        const text = "RISO_SCREEN_W=" + Math.round(x1 - x0) + "\nRISO_SCREEN_H=" + Math.round(y1 - y0)
            + "\nRISO_PRIMARY=" + Math.round(p.width * pr) + "x" + Math.round(p.height * pr)
            + "+" + Math.round(p.x * pr) + "+" + Math.round(p.y * pr) + "\n"
        if (text === last) return
        const first = last === ""
        last = text
        out.setText(text)
        // riso-session drew the wallpaper for the first layout already
        if (!first) Riso.run(["nice", "-n", "10", Paths.tool("riso-wallpaper")])
    }

    property FileView out: FileView {
        path: Paths.run + "/screen"
        atomicWrites: true
        printErrors: false
        preload: false
    }
}
