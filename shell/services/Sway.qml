pragma Singleton

import QtQuick
import Quickshell
import Quickshell.I3
import Quickshell.Io

// What sway knows that the I3 module does not tell: key bindings meant for
// the shell (`bindsym … nop riso <panel>`), the binding mode, and where the
// windows are, for the shadows the desk draws under them.
Singleton {
    id: root

    // nop riso <words>: emitted with the words after "riso"
    signal command(var args)

    property string mode: "default"

    // Per output name: { windows: [{ x, y, width, height, focused }],
    // empty: bool, fullscreen: bool }, in output coordinates.
    property var outputs: ({})

    // The tree is only read when something on screen uses it.
    readonly property bool wantTree: Settings.shadows || Settings.deskCard

    function dispatch(cmd: string): void {
        I3.dispatch(cmd);
    }

    function layoutOf(name: string): var {
        return outputs[name] || { windows: [], empty: true, fullscreen: false };
    }

    I3IpcListener {
        id: listener
        // Subscribed once the shell has loaded: set at creation, Quickshell
        // 0.3 connects twice and logs a spurious disconnect.
        onIpcEvent: event => {
            switch (event.type) {
            case "binding": {
                let data;
                try { data = JSON.parse(event.data); } catch (e) { return; }
                const cmd = ((data.binding || {}).command || "").trim();
                const m = cmd.match(/^nop\s+riso\s+(.+)$/);
                if (m) root.command(m[1].split(/\s+/));
                // Layout, split and resize keys change the tree without a
                // window event: any other binding may have moved something.
                else root.refresh();
                break;
            }
            case "mode": {
                try { root.mode = JSON.parse(event.data).change || "default"; } catch (e) {}
                break;
            }
            default:
                root.refresh();
            }
        }
    }

    // ── The tree ──────────────────────────────────────────────────────────
    function refresh(): void {
        if (!wantTree) return;
        settle.restart();
    }
    onWantTreeChanged: {
        if (wantTree) refresh();
        else { last = ""; outputs = ({}); }
    }

    // A burst of events (a window opens: new, focus, title) becomes one read.
    Timer {
        id: settle
        interval: 24
        onTriggered: {
            if (tree.running) root.pending = true;
            else tree.running = true;
        }
    }
    property bool pending: false

    // Sway says nothing when the mouse resizes tiled windows, or when a
    // script runs a layout command. While a screen shows two or more
    // windows, a slow look catches those; nothing redraws unless it moved.
    readonly property bool watching: {
        if (!Settings.shadows || Session.locked) return false;
        for (const name in outputs)
            if (outputs[name].windows.length > 1) return true;
        return false;
    }
    Timer {
        running: root.wantTree && root.watching
        interval: 1000
        repeat: true
        onTriggered: root.refresh()
    }
    property string last: ""

    Process {
        id: tree
        command: ["swaymsg", "-r", "-t", "get_tree"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try { data = JSON.parse(text); } catch (e) { return; }
                const next = root.collect(data);
                const key = JSON.stringify(next);
                if (key === root.last) return;
                root.last = key;
                root.outputs = next;
            }
        }
        onExited: if (root.pending) { root.pending = false; running = true; }
    }

    function collect(rootNode: var): var {
        const result = {};
        for (const out of rootNode.nodes || []) {
            if (out.type !== "output" || out.name.startsWith("__")) continue;
            const ox = out.rect.x, oy = out.rect.y;
            const entry = { windows: [], empty: true, fullscreen: false };
            const ws = (out.nodes || []).find(w => w.type === "workspace" && w.name === out.current_workspace);
            if (ws) {
                const add = (n, withDeco) => {
                    const deco = withDeco ? n.deco_rect.height : 0;
                    entry.windows.push({
                        x: n.rect.x - ox,
                        y: n.rect.y - oy - deco,
                        width: n.rect.width,
                        height: n.rect.height + deco,
                        focused: !!n.focused || hasFocus(n)
                    });
                };
                const walk = n => {
                    if (n.fullscreen_mode === 1) entry.fullscreen = true;
                    const kids = n.nodes || [];
                    if (kids.length === 0) {
                        if (n.type === "con" && n.visible !== false) add(n, true);
                        return;
                    }
                    // Tabs and stacks: one panel for the whole container.
                    if (n.layout === "tabbed" || n.layout === "stacked") {
                        add(n, n.type === "con");
                        return;
                    }
                    kids.forEach(walk);
                };
                (ws.nodes || []).forEach(walk);
                // Floating windows cast no shadow: the desk is under the tiled
                // ones too, so theirs would show as strays in the gaps (and
                // sway does not say when the mouse drags them).
                for (const f of ws.floating_nodes || [])
                    if (f.fullscreen_mode === 1) entry.fullscreen = true;
                entry.empty = (ws.nodes || []).length === 0 && (ws.floating_nodes || []).length === 0;
            }
            result[out.name] = entry;
        }
        return result;
    }

    function hasFocus(n: var): bool {
        if (n.focused) return true;
        for (const k of n.nodes || []) if (hasFocus(k)) return true;
        for (const k of n.floating_nodes || []) if (hasFocus(k)) return true;
        return false;
    }

    Timer {
        running: true
        interval: 0
        onTriggered: listener.subscriptions = ["binding", "window", "workspace", "mode", "output"]
    }

    Component.onCompleted: refresh()
}
