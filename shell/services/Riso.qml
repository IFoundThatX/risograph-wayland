pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The CLI does the work (it checks input and keeps sway, foot and the
// files in step); the shell only asks.
Singleton {
    id: root

    // Fire and forget, but not in silence: RISO_NOTIFY has riso put an
    // error on screen as a notice too, so a button that cannot do its job
    // says why instead of seeming dead.
    function run(args: var): void {
        Quickshell.execDetached(command(args));
    }
    // The same command line, for a caller that runs it itself to know when
    // it is done.
    function command(args: var): var {
        return ["env", "RISO_NOTIFY=1", Paths.riso].concat(args);
    }
    // A terminal that runs a command and waits for Enter, so its output
    // can be read (sudo prompts, the doctor's report).
    function runHeld(line: string): void {
        run(["term", "--", "sh", "-c", "eval \"$1\"; printf '\\033[2mEnter closes this window.\\033[0m '; read _", "sh", line]);
    }

    // A folder for such a line, from ~ and in quotes only when it needs
    // them: the line is the window's title, on camera too.
    function folder(path: string): string {
        const word = Paths.tilde(path);
        return /^[\w.\/~-]+$/.test(word) ? word : "'" + word.replace(/'/g, "'\\''") + "'";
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
