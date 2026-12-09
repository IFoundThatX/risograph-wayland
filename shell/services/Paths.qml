pragma Singleton

import QtQuick
import Quickshell

// Where Risograph keeps things: the same places bin/riso uses.
Singleton {
    readonly property string home: Quickshell.env("HOME") || "/tmp"
    readonly property string config: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/risograph"
    readonly property string data: (Quickshell.env("XDG_DATA_HOME") || home + "/.local/share") + "/risograph"
    readonly property string state: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/risograph"
    readonly property string runtime: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/risograph"
    // Your own sway settings, read after Risograph's.
    readonly property string swayExtras: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/sway/config.d"

    // The CLI, by absolute path: the shell never depends on PATH.
    readonly property string riso: data + "/bin/riso"

    // ~/x for display
    function tilde(path: string): string {
        if (path === home) return "~";
        return path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
    }
}
