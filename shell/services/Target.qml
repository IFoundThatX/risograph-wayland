pragma Singleton
import QtQuick
import Quickshell

// The machine you are working against, as riso-target keeps it
// (~/.local/state/risograph/target: "ADDRESS [NAME]"). Shown on the bar and
// exported as $RHOST/$TARGET by the prompt.
Singleton {
    id: root

    property string address: ""
    property string name: ""
    readonly property bool active: address !== ""
    property int serial: 0              // bumps when the target changes: the stamp re-inks

    // the same checks riso-target makes
    function valid(addr) { return /^[0-9A-Za-z.:_-]{1,64}$/.test(addr) }
    function validName(n) { return /^[0-9A-Za-z._ -]{0,40}$/.test(n) }

    function apply(addr, label) {
        Riso.tool("riso-target", label ? [addr].concat(label.split(/\s+/)) : [addr])
    }
    function clear() { Riso.tool("riso-target", ["clear"]) }
    function reload() { file.reload() }

    function hostsLine(domain) {
        if (!active || !name) return ""
        return address + "\t" + name.toLowerCase().replace(/ /g, "-") + "." + (domain || "htb")
    }

    property WatchedFile file: WatchedFile {
        path: Paths.state + "/target"
        onUpdated: {
            const parts = text.trim().split(/\s+/)
            const addr = parts[0] || ""
            const label = parts.slice(1).join(" ")
            if (addr === root.address && label === root.name) return
            root.address = addr
            root.name = label
            root.serial++
        }
    }
}
