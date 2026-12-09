pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The CLI does the work (it checks input and keeps sway, foot and the
// files in step); the shell only asks.
Singleton {
    id: root

    // Fire and forget.
    function run(args: var): void {
        Quickshell.execDetached([Paths.riso].concat(args));
    }

    // Run and hear back: done(ok, output). One at a time; a second call
    // while one runs is refused (the panels disable their buttons meanwhile).
    property bool busy: proc.running
    property var callback: null

    function ask(args: var, done: var): bool {
        if (proc.running) return false;
        callback = done;
        proc.command = [Paths.riso].concat(args);
        proc.running = true;
        return true;
    }

    Process {
        id: proc
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            const cb = root.callback;
            root.callback = null;
            // riso prefixes its errors with "riso: "
            const text = (code === 0 ? out.text : err.text).replace(/^riso:\s*/gm, "").trim();
            if (cb) cb(code === 0, text);
        }
    }
}
