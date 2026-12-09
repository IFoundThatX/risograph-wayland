pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording, as `riso rec` left it in $XDG_RUNTIME_DIR/risograph/rec.
Singleton {
    id: root

    property bool recording: false
    property real started: 0
    property string file: ""

    readonly property string clock: {
        const s = recording ? Math.max(0, Time.epoch - started) : 0;
        const mm = String(Math.floor(s / 60) % 60).padStart(2, "0");
        const ss = String(s % 60).padStart(2, "0");
        return s >= 3600 ? Math.floor(s / 3600) + ":" + mm + ":" + ss : mm + ":" + ss;
    }

    function toggle(): void {
        Quickshell.execDetached([Paths.riso, "rec", "toggle"]);
    }

    function parse(text: string): void {
        const pid = (text.match(/^PID=(\d+)$/m) || [])[1];
        recording = !!pid;
        started = parseInt((text.match(/^STARTED=(\d+)$/m) || [])[1]) || 0;
        file = (text.match(/^FILE=(.*)$/m) || [])[1] || "";
    }

    // The bar shows a running clock: the shell ticks each second only then.
    Binding {
        target: Time
        property: "seconds"
        value: root.recording
    }

    FileView {
        id: state
        path: Paths.runtime + "/rec"
        watchChanges: true
        printErrors: false
        blockLoading: true
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: root.parse("")
    }

    Component.onCompleted: parse(state.text())
}
