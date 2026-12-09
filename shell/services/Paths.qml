pragma Singleton
import QtQuick
import Quickshell

// Where Risograph keeps things: the same XDG locations the riso-* tools use
// (scripts/riso-lib), so the shell and the tools always agree.
Singleton {
    function env(name, fallback) {
        const v = Quickshell.env(name)
        return (v === undefined || v === null || String(v) === "") ? fallback : String(v)
    }

    readonly property string home: env("HOME", "/root")
    readonly property string conf: env("XDG_CONFIG_HOME", home + "/.config") + "/risograph"
    readonly property string state: env("XDG_STATE_HOME", home + "/.local/state") + "/risograph"
    readonly property string cache: env("XDG_CACHE_HOME", home + "/.cache") + "/risograph"
    readonly property string data: env("XDG_DATA_HOME", home + "/.local/share") + "/risograph"
    // riso-session exports RISO_RUN (and creates it) before starting the shell
    readonly property string run: env("RISO_RUN", env("XDG_RUNTIME_DIR", "/tmp") + "/risograph")
    readonly property string bin: env("RISO_BIN", home + "/.local/bin")
    readonly property string user: env("USER", env("LOGNAME", "user"))

    function tool(name) { return bin + "/" + name }
    function url(path) { return "file://" + path }
}
