pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history, in memory only: never written to disk.
//
// On Wayland only the focused window hears the clipboard change, and the
// shell rarely has focus, so one `wl-paste --watch` (wlr-data-control: sway
// tells it about every change) hands each new copy over, separated by NULs
// so a copy may hold newlines. A copy a password manager marks as secret
// (x-kde-passwordManagerHint, set by KeePassXC and friends) is left out: the
// watcher looks at what is offered before taking the text.
//
// Copies go out through wl-copy, which needs no focus either and keeps
// serving the text after the panel that copied it has closed.
Singleton {
    id: root

    property var items: []              // [{ text, time }], newest first
    readonly property int limit: 50

    function start() { return true }

    property Process watcher: Process {
        // after the tool probe, so the command is already the guarded one
        running: Settings.clipboard && Tools.ready && Tools.has("wl-paste")
        command: Tools.guard(["wl-paste", "--no-newline", "--watch", "sh", "-c",
            "case $(wl-paste --list-types 2>/dev/null) in " +
            "*x-kde-passwordManagerHint*) cat >/dev/null ;; " +
            "*text/plain*|*UTF8_STRING*|*TEXT*|*STRING*) head -c 65536 ;; " +
            "*) cat >/dev/null ;; esac; printf '\\0'"])
        stdout: SplitParser {
            splitMarker: "\u0000"
            onRead: text => root.add(text)
        }
        // wl-paste gives up when the compositor goes; it comes back with it
        onExited: if (Settings.clipboard) revive.restart()
    }
    property Timer revive: Timer {
        interval: 5000
        onTriggered: if (Settings.clipboard && !root.watcher.running) root.watcher.running = true
    }

    function add(t) {
        if (!Settings.clipboard || !t || !t.trim()) return
        if (items.length && items[0].text === t) return
        items = [{ text: t, time: Date.now() }].concat(items.filter(i => i.text !== t)).slice(0, limit)
    }

    function copy(t) {
        if (!t) return
        Riso.spawn(["wl-copy", "--", t])
        add(t)
    }

    // Both selections empty (the selection panel's "clear").
    function clearSelections() {
        Riso.spawn(["wl-copy", "--clear"])
        Riso.spawn(["wl-copy", "--primary", "--clear"])
    }

    function remove(index) { items = items.filter((x, i) => i !== index) }
    function clear() { items = [] }

    // What the clipboard and the primary selection hold right now.
    signal selectionsRead(string clipboard, string primary)
    function readSelections() { selections.running = true }

    property Process selections: Process {
        command: ["sh", "-c", "wl-paste --no-newline 2>/dev/null | head -c 4096; printf '\\n\\036\\n'; wl-paste --primary --no-newline 2>/dev/null | head -c 4096"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.split("\n\u001e\n")
                root.selectionsRead(parts[0] || "", parts[1] || "")
            }
        }
    }
}
