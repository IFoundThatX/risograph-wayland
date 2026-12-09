import QtQuick
import Quickshell.Io

// A small text file the shell follows.
//
// The riso-* tools never edit a file in place: they write a new one and
// rename it over the old (a reader can never see half a file). A watch set on
// the old file would go quiet after that first change, so every change reads
// the file again, which also re-arms the watch on what is now at the path.
// The tools ping the shell over IPC after writing too (riso-ctl reload ...),
// which covers a file that did not exist yet when the watch was set.
QtObject {
    id: root

    property string path
    property string text: ""
    property bool exists: false
    property bool ready: false          // the first read has been attempted
    signal updated()

    function reload() { view.reload() }

    // Write it (atomically: a new file renamed over the old). The text is
    // taken at once, so a binding on it does not wait for the watch.
    function write(t) {
        view.setText(t)
        take(t, true)
    }

    readonly property FileView view: FileView {
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: this.reload()
        onLoaded: root.take(this.text(), true)
        onLoadFailed: root.take("", false)
    }

    function take(t, ok) {
        root.exists = ok
        root.ready = true
        if (t !== root.text) {
            root.text = t
            root.updated()
        }
    }

    // KEY=value / KEY="value" lines (shell syntax, as riso-lib writes them)
    function pairs() {
        const out = {}
        for (const raw of root.text.split("\n")) {
            const line = raw.trim()
            if (!line || line[0] === "#") continue
            const m = /^([A-Z][A-Z0-9_]*)=(.*)$/.exec(line)
            if (!m) continue
            let v = m[2].trim()
            if ((v[0] === '"' && v.endsWith('"')) || (v[0] === "'" && v.endsWith("'")))
                v = v.slice(1, -1)
            out[m[1]] = v
        }
        return out
    }
}
