pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which helper programs this VM has, asked once at start (one shell, one
// fork), so features can step aside instead of failing every time.
Singleton {
    id: root

    property var have: ({})
    property bool ready: false
    property string picomPrint: ""

    function has(name) { return root.have[name] === true }

    // A long-running child (ip monitor, pactl subscribe, picom) dies with
    // the shell this way, even when the shell is killed or crashes, instead
    // of piling up as orphans across restarts.
    function guard(argv) {
        return (has("pdeathsig") ? ["setpriv", "--pdeathsig", "TERM", "--"] : []).concat(argv)
    }

    property Process probe: Process {
        running: true
        // Also: picom's size and mtime, so its crash-safe mode is remembered
        // per build; and whether setpriv can tie a child's life to ours.
        command: ["sh", "-c",
            "for c in xclip pactl wpctl ip setpriv picom notify-send maim i3-msg feh " +
            "systemctl loginctl xss-lock brightnessctl playerctl; do " +
            "command -v \"$c\" >/dev/null 2>&1 && echo \"$c\"; done; " +
            "p=$(command -v picom) && stat -L -c 'picom-fp %s:%Y' \"$p\" 2>/dev/null; " +
            "setpriv --pdeathsig TERM -- true 2>/dev/null && echo pdeathsig; true"]
        stdout: SplitParser {
            onRead: line => {
                const t = line.trim()
                if (t.startsWith("picom-fp ")) {
                    root.picomPrint = t.substring(9)
                    return
                }
                const h = Object.assign({}, root.have)
                h[t] = true
                root.have = h
            }
        }
        onExited: root.ready = true
    }
}
