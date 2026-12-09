pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Runs picom, and keeps the session usable when it crashes.
//
// picom 13 segfaults rendering a zero-radius shadow, which is exactly the
// hard ink plate this look wants; it happens when the first shadowed window
// maps, which may be long after start. The first crash switches to a 1px
// radius (visually the same plate) and remembers that for this picom build;
// more than three crashes in ten minutes leave the session uncomposited, and
// the shell draws opaque instead of see-through.
//
// picom runs under `setpriv --pdeathsig TERM`, so it dies with the shell and
// never outlives it unsupervised.
Singleton {
    id: root

    property bool started: false
    property bool external: false       // another compositor holds the screen
    property bool gaveUp: false
    property bool stopping: false
    property double launchedAt: 0
    property var crashes: []

    readonly property bool running: proc.running
    readonly property bool composited: running || external
    readonly property bool wanted: Settings.compositor && Tools.has("picom") && conf.exists
    readonly property bool safe: Tools.picomPrint !== "" && safeMark.text.trim() === Tools.picomPrint
    readonly property string state: running ? (safe ? "supervised (safe mode)" : "supervised")
        : external ? "external" : gaveUp ? "gave up" : "off"

    function start() {
        started = true
        sync()
    }

    // The setting changed, or startup: switching it on retries.
    function sync() {
        if (!started || !Tools.ready || !Settings.loaded || !conf.ready || !safeMark.ready) return
        if (wanted) {
            gaveUp = false
            launch()
        } else {
            stop()
        }
    }

    property Connections toolsWatch: Connections {
        target: Tools
        function onReadyChanged() { root.sync() }
    }
    property Connections settingsWatch: Connections {
        target: Settings
        function onLoadedChanged() { root.sync() }
    }

    function launch() {
        if (proc.running || again.running || Riso.quitting) return
        external = false
        stopping = false
        proc.command = Tools.guard(["picom", "--config", conf.path]
            .concat(safe ? ["--shadow-radius", "1"] : []))
        launchedAt = Date.now()
        proc.running = true
    }

    function stop() {
        again.stop()
        if (proc.running) {
            stopping = true
            proc.signal(15)
        }
    }

    // picom re-reads its config on SIGUSR1 (riso-theme re-renders it for
    // every theme: the shadow is the theme's plate colour).
    function reload() { if (proc.running) reloadSoon.restart() }

    property Timer reloadSoon: Timer {
        interval: 150
        onTriggered: if (root.proc.running) root.proc.signal(10)
    }

    property Process proc: Process {
        stdout: SplitParser {}
        stderr: SplitParser {
            onRead: line => {
                if (/already running/i.test(line)) root.external = true
            }
        }
        onExited: (code, status) => root.exited(code, status)
    }

    function exited(code, status) {
        if (stopping || Riso.quitting) {
            stopping = false
            return
        }
        if (external) return
        if (code === 0 && status === 0) return
        const now = Date.now()
        crashes = crashes.filter(t => now - t < 600000).concat([now])
        const ran = now - launchedAt
        if (!safe && Tools.picomPrint !== "") {
            console.warn("picom crashed after", (ran / 1000).toFixed(1) + "s; retrying with a 1px shadow radius")
            safeMark.write(Tools.picomPrint + "\n")
            again.interval = 300
            again.start()
        } else if (crashes.length <= 3) {
            again.interval = 1000
            again.start()
        } else {
            gaveUp = true
            console.warn("picom keeps crashing; running without a compositor")
            Notices.local("COMPOSITOR", "picom keeps crashing, so the session runs without "
                          + "shadows. Toggle it from SUPER+CTRL+O once fixed.", 0)
        }
    }

    property Timer again: Timer {
        onTriggered: if (root.wanted && !Riso.quitting) root.launch()
    }

    property WatchedFile conf: WatchedFile {
        path: Paths.conf + "/picom.conf"
        onUpdated: root.reload()
        onReadyChanged: root.sync()
    }

    // read before the first launch: a build known to crash starts safe
    property WatchedFile safeMark: WatchedFile {
        path: Paths.state + "/picom-safe"
        onReadyChanged: root.sync()
    }
}
