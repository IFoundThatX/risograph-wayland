pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history, in memory only: never written to disk.
//
// Qt hears every change of owner on X11 by itself, so nothing polls. A copy
// a password manager marks as secret (x-kde-passwordManagerHint, set by
// KeePassXC and friends) is left out; checking costs one xclip read per copy.
Singleton {
    id: root

    property var items: []              // [{ text, time }], newest first
    readonly property int limit: 50
    property string pending: ""

    function start() { return true }

    property Connections watch: Connections {
        target: Quickshell
        function onClipboardTextChanged() { root.changed() }
    }

    function changed() {
        if (!Settings.clipboard) return
        const t = Quickshell.clipboardText
        if (!t || !t.trim() || t.length > 65536) return
        if (items.length && items[0].text === t) return
        if (Tools.has("xclip")) {
            pending = t
            targets.running = false
            targets.running = true
        } else {
            add(t)
        }
    }

    property Process targets: Process {
        command: ["xclip", "-selection", "clipboard", "-o", "-t", "TARGETS"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.indexOf("x-kde-passwordManagerHint") < 0) root.add(root.pending)
                root.pending = ""
            }
        }
    }

    function add(t) {
        if (!t) return
        items = [{ text: t, time: Date.now() }].concat(items.filter(i => i.text !== t)).slice(0, limit)
    }

    function copy(t) {
        Quickshell.clipboardText = t
        add(t)
    }

    function remove(index) { items = items.filter((x, i) => i !== index) }
    function clear() { items = [] }

    // What X holds right now, for the selection panel: CLIPBOARD and PRIMARY.
    signal selectionsRead(string clipboard, string primary)
    function readSelections() { selections.running = true }

    property Process selections: Process {
        command: ["sh", "-c", "xclip -selection clipboard -o 2>/dev/null | head -c 4096; printf '\\n\\036\\n'; xclip -selection primary -o 2>/dev/null | head -c 4096"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.split("\n\u001e\n")
                root.selectionsRead(parts[0] || "", parts[1] || "")
            }
        }
    }
}
