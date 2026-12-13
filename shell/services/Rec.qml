pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording, as `riso rec` left it in $XDG_RUNTIME_DIR/risograph/rec.
Singleton {
    id: root

    property int pid: 0
    property real started: 0
    // wf-recorder ended by itself (an encoder error, a full disk, the output
    // gone): riso only clears the file when it stops a recording.
    property bool ended: false
    readonly property bool recording: pid > 0 && !ended

    readonly property string clock: {
        const s = recording ? Math.max(0, Time.epoch - started) : 0;
        const mm = String(Math.floor(s / 60) % 60).padStart(2, "0");
        const ss = String(s % 60).padStart(2, "0");
        return s >= 3600 ? Math.floor(s / 3600) + ":" + mm + ":" + ss : mm + ":" + ss;
    }

    // Start or stop, as the shell shows it (the launcher names one): not
    // `riso rec toggle`, which starts a new recording when the one shown
    // has just ended. One at a time: a click while riso is still starting
    // or stopping is dropped, not answered with riso's "a recording is
    // starting or stopping".
    function toggle(): void {
        run(recording ? "stop" : "start");
    }
    function stop(): void {
        run("stop");
    }
    function run(what: string): void {
        if (rec.running) return;
        rec.command = Riso.command(["rec", what]);
        rec.running = true;
    }

    function parse(text: string): void {
        const next = parseInt((text.match(/^PID=(\d+)$/m) || [])[1]) || 0;
        if (next !== pid) ended = false;
        pid = next;
        started = parseInt((text.match(/^STARTED=(\d+)$/m) || [])[1]) || 0;
    }

    Process {
        id: rec
    }

    // The bar shows a running clock: the shell ticks each second only then.
    Binding {
        target: Time
        property: "seconds"
        value: root.recording
    }

    StateFile {
        path: Paths.runtime + "/rec"
        onRead: text => root.parse(text)
    }

    // Is wf-recorder still there? A look in /proc every two seconds while
    // recording (a file read, not a process), or the REC chip would count
    // on over a recorder that is gone.
    FileView {
        id: alive
        path: root.pid > 0 ? "/proc/" + root.pid + "/stat" : ""
        printErrors: false
        onLoadFailed: {
            if (root.pid === 0 || root.ended) return;
            root.ended = true;
            settle.restart();
        }
    }
    Timer {
        running: root.recording
        interval: 2000
        repeat: true
        onTriggered: alive.reload()
    }
    // A recording that riso stops ends the same way, its file cleared a
    // moment later: past that moment, the file is a dead recorder's, and
    // `riso rec stop` clears it and says so.
    Timer {
        id: settle
        interval: 1000
        onTriggered: if (root.ended) root.stop()
    }
}
