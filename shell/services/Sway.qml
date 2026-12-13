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

    // Per output name: { workspace, windows: [{ x, y, width, height,
    // focused, ids }], empty: bool, fullscreen: bool }, in output
    // coordinates; ids are sway's, of the windows a panel stands for.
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
                root.forget(event);
                root.refresh();
            }
        }
    }

    // A window that closes, moves or floats, and a workspace that leaves
    // the screen, take their shadows with them now: the next look at the
    // tree (a process and a parse, a few frames on a slow VM) brings the
    // rest, and until then a shadow would stand where nothing is.
    function forget(event: var): void {
        if (event.type !== "window" && event.type !== "workspace") return;
        let data;
        try { data = JSON.parse(event.data); } catch (e) { return; }
        const next = Object.assign({}, outputs);
        let changed = false;
        if (event.type === "window") {
            if (["close", "move", "floating"].indexOf(data.change) < 0) return;
            const id = (data.container || {}).id;
            for (const name in outputs) {
                const out = outputs[name];
                const windows = [];
                for (const w of out.windows) {
                    const ids = w.ids || [];
                    if (ids.indexOf(id) < 0) { windows.push(w); continue; }
                    changed = true;
                    // A tab or a stack keeps its panel while others are in it.
                    if (ids.length > 1)
                        windows.push(Object.assign({}, w, { ids: ids.filter(i => i !== id) }));
                }
                next[name] = Object.assign({}, out, { windows: windows });
            }
        } else if (data.change === "focus") {
            const ws = data.current || {};
            const out = outputs[ws.output];
            if (out && out.workspace !== ws.name && out.windows.length > 0) {
                next[ws.output] = Object.assign({}, out, { windows: [] });
                changed = true;
            }
        }
        if (!changed) return;
        // The tree as last read no longer matches the screen: the next read
        // must land even when it brings back the same, and one already on
        // its way saw the window still there.
        last = "";
        generation++;
        outputs = next;
    }
    property int generation: 0     // bumped by forget()
    property int readAt: 0         // the generation a read started in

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
    // Not under a fullscreen window, which hides the shadows: leaving
    // fullscreen is an event.
    readonly property bool watching: {
        if (!Settings.shadows || Session.locked) return false;
        for (const name in outputs)
            if (outputs[name].windows.length > 1 && !outputs[name].fullscreen) return true;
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
        onRunningChanged: if (running) root.readAt = root.generation
        stdout: StdioCollector {
            onStreamFinished: {
                // Stale: forget() has run since, and its refresh() reads again.
                if (root.readAt !== root.generation) return;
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
            const entry = { workspace: out.current_workspace, windows: [], empty: true, fullscreen: false };
            const ws = (out.nodes || []).find(w => w.type === "workspace" && w.name === out.current_workspace);
            if (ws) {
                const tiled = ws.nodes || [];
                const floating = ws.floating_nodes || [];
                // n stands for the windows under it; rect is what it covers.
                const add = (n, rect) => {
                    entry.windows.push({
                        x: rect.x - ox,
                        y: rect.y - oy,
                        width: rect.width,
                        height: rect.height,
                        focused: hasFocus(n),
                        ids: leafIds(n)
                    });
                };
                // sway gives a container's rect without its title bar, and
                // deco_rect is that one title bar.
                const withTitle = n => ({
                    x: n.rect.x,
                    y: n.rect.y - n.deco_rect.height,
                    width: n.rect.width,
                    height: n.rect.height + n.deco_rect.height
                });
                const walk = n => {
                    const kids = n.nodes || [];
                    if (kids.length === 0) {
                        if (n.type === "con" && n.visible !== false) add(n, withTitle(n));
                        return;
                    }
                    // Tabs and stacks: one panel for the whole container.
                    if (n.layout === "tabbed" || n.layout === "stacked") {
                        add(n, withTitle(n));
                        return;
                    }
                    kids.forEach(walk);
                };
                // A workspace in tabs or a stack (`layout stacking` on an
                // empty one) holds the windows itself: one panel, the
                // workspace's rect (inside the gaps), as a tabbed container
                // gets. Walked, a stack's window would come out short at the
                // top (sway moves its rect down past every title in the
                // stack, not one), and a tab bar over a split would go
                // without its shadow.
                if (tiled.length > 0 && (ws.layout === "tabbed" || ws.layout === "stacked"))
                    add({ nodes: tiled }, ws.rect);
                else
                    tiled.forEach(walk);
                // Floating windows cast no shadow: the desk is under the tiled
                // ones too, so theirs would show as strays in the gaps (and
                // sway does not say when the mouse drags them).
                const full = n => n.fullscreen_mode === 1 || (n.nodes || []).some(full);
                entry.fullscreen = tiled.some(full) || floating.some(full);
                entry.empty = tiled.length === 0 && floating.length === 0;
            }
            result[out.name] = entry;
        }
        return result;
    }

    function leafIds(n: var): var {
        const kids = n.nodes || [];
        if (kids.length === 0) return [n.id];
        let ids = [];
        for (const k of kids) ids = ids.concat(leafIds(k));
        return ids;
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
