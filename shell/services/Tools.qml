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

    function has(name) { return root.have[name] === true }

    // A long-running child (ip monitor, pactl subscribe, wl-paste --watch)
    // dies with the shell this way, even when the shell is killed or
    // crashes, instead of piling up as orphans across restarts.
    function guard(argv) {
        return (has("pdeathsig") ? ["setpriv", "--pdeathsig", "TERM", "--"] : []).concat(argv)
    }

    property Process probe: Process {
        running: true
        // Also: whether setpriv can tie a child's life to ours.
        command: ["sh", "-c",
            "for c in wl-copy wl-paste swaymsg grim slurp pactl wpctl ip setpriv notify-send " +
            "systemctl loginctl brightnessctl playerctl swaylock; do " +
            "command -v \"$c\" >/dev/null 2>&1 && echo \"$c\"; done; " +
            "setpriv --pdeathsig TERM -- true 2>/dev/null && echo pdeathsig; true"]
        stdout: SplitParser {
            onRead: line => {
                const h = Object.assign({}, root.have)
                h[line.trim()] = true
                root.have = h
            }
        }
        onExited: root.ready = true
    }
}
