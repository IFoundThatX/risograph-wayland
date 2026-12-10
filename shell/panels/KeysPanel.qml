import QtQuick
import Quickshell.Io
import qs.services
import qs.ui

// Every key binding, read from the installed keys.conf and then your
// ~/.config/sway/config.d/*.conf: a `## Group: What` line describes the
// bindsym under it, `##! Group: What = KEYS` a family.
Sheet {
    id: root

    label: "keys · rebind in " + Paths.tilde(Paths.swayExtras)
    width: 1180

    property var groups: []

    function keyName(k: string): string {
        const names = {
            "$mod": "SUPER", "Mod4": "SUPER", "Mod1": "ALT", "Ctrl": "CTRL", "Control": "CTRL",
            "Shift": "SHIFT", "Return": "ENTER", "space": "SPACE", "slash": "/", "Escape": "ESC",
            "Print": "PRTSC", "minus": "-", "Tab": "TAB", "$left": "H", "$down": "J", "$up": "K",
            "$right": "L", "Left": "←", "Right": "→", "Up": "↑", "Down": "↓"
        };
        return names[k] || k.toUpperCase();
    }

    // sway's spelling of a combination, made comparable: "$mod+Shift+t",
    // "Shift+Mod4+T" and "mod4+shift+t" are the same keys.
    function combo(spec: string): string {
        const alias = { "$mod": "mod4", "super": "mod4", "control": "ctrl", "alt": "mod1",
                        "$left": "h", "$down": "j", "$up": "k", "$right": "l" };
        const parts = spec.split("+").map(p => alias[p.toLowerCase()] || p.toLowerCase());
        const key = parts.pop();
        return parts.sort().concat([key]).join("+");
    }

    // In the order sway reads them: Risograph's keys, then yours. A later
    // bindsym of the same keys replaces the line (described or not), an
    // unbindsym takes it away; bindings inside a mode { } are not listed.
    function parse(text: string): void {
        const entries = [];
        const live = {};
        let pending = null;
        let inMode = false;
        for (const raw of text.split("\n")) {
            const line = raw.trim();
            if (inMode) {
                if (line === "}") inMode = false;
                continue;
            }
            if (/^mode\s.*\{$/.test(line)) {
                inMode = true;
                pending = null;
                continue;
            }
            let m = line.match(/^##!\s*([^:]+):\s*(.+?)\s*=\s*(.+)$/);
            if (m) {
                // "$mod+Shift+1 … 0": the combination, then the rest as caps
                const parts = m[3].split(/\s+/);
                const keys = parts[0].split("+").map(keyName).concat(parts.slice(1).map(p => p === "…" ? "…" : keyName(p)));
                entries.push({ group: m[1].trim(), what: m[2], keys: keys, dead: false });
                pending = null;
                continue;
            }
            m = line.match(/^##\s*([^:!]+):\s*(.+)$/);
            if (m) {
                pending = { group: m[1].trim(), what: m[2].trim() };
                continue;
            }
            m = line.match(/^(un)?bindsym\s+(?:--\S+\s+)*(\S+)/);
            if (m) {
                const c = combo(m[2]);
                if (live[c]) {
                    live[c].dead = true;
                    delete live[c];
                }
                if (!m[1] && pending) {
                    const e = { group: pending.group, what: pending.what, keys: m[2].split("+").map(keyName), dead: false };
                    entries.push(e);
                    live[c] = e;
                }
                pending = null;
                continue;
            }
            // A description belongs to the bindsym right under it.
            if (line !== "" && !line.startsWith("#")) pending = null;
        }

        const out = [], byName = {};
        for (const e of entries) {
            if (e.dead) continue;
            if (!byName[e.group]) {
                byName[e.group] = { name: e.group, rows: [] };
                out.push(byName[e.group]);
            }
            const rows = byName[e.group].rows;
            const last = rows[rows.length - 1];
            // Two bindings, one description: one line, "A or B".
            if (last && last.what === e.what) last.keys = last.keys.concat(["|"], e.keys);
            else rows.push({ what: e.what, keys: e.keys.slice() });
        }
        groups = out;
    }

    // Risograph's file at once (the sheet opens full); yours a moment later.
    property string extras: ""
    FileView {
        id: file
        path: Paths.data + "/sway/keys.conf"
        printErrors: false
        blockLoading: true
        onLoaded: root.parse(text() + "\n" + root.extras)
    }
    Process {
        running: true
        command: ["sh", "-c", "for f in \"$1\"/*.conf; do [ -f \"$f\" ] && { cat \"$f\"; echo; }; done", "sh", Paths.swayExtras]
        stdout: StdioCollector {
            onStreamFinished: {
                root.extras = text;
                if (text.indexOf("bindsym") >= 0) root.parse(file.text() + "\n" + text);
            }
        }
    }
    Component.onCompleted: parse(file.text())

    // Three columns, filled in order; each group a small panel. The cards
    // sit a gutter apart face to face: their shadow is inside the column.
    Row {
        id: cols
        spacing: Theme.gutter - Theme.elevMedium
        readonly property real colWidth: (parent.width - 2 * spacing) / 3

        Repeater {
            model: 3
            Column {
                id: col
                required property int index
                width: cols.colWidth
                spacing: Theme.gutter

                Repeater {
                    // Balance by rows: greedy, in order.
                    model: {
                        const heights = [0, 0, 0], buckets = [[], [], []];
                        for (const g of root.groups) {
                            const i = heights.indexOf(Math.min(...heights));
                            buckets[i].push(g);
                            heights[i] += g.rows.length + 2;
                        }
                        return buckets[col.index];
                    }

                    Raised {
                        id: group
                        required property var modelData
                        width: col.width - Theme.elevMedium
                        height: rows.implicitHeight + 2 * 16

                        Column {
                            id: rows
                            x: 18
                            y: 16
                            width: parent.width - 2 * 18
                            spacing: 8

                            Meta {
                                text: group.modelData.name
                                color: Theme.red
                                size: 11
                                tracking: 0.12
                                bottomPadding: 3
                            }
                            Repeater {
                                model: group.modelData.rows
                                Item {
                                    id: line
                                    required property var modelData
                                    width: rows.width
                                    // Long key sets go under their line rather
                                    // than squeeze it into a narrow column:
                                    // a line wraps only when it is long anyway.
                                    readonly property real room: width - caps.width - 12
                                    readonly property bool stacked: natural.advanceWidth > room && room < width * 0.6

                                    TextMetrics {
                                        id: natural
                                        text: line.modelData.what
                                        font: what.font
                                    }
                                    height: stacked ? what.implicitHeight + 5 + caps.height
                                                    : Math.max(caps.height, what.implicitHeight)

                                    Text {
                                        id: what
                                        y: line.stacked ? 0 : Math.round((line.height - implicitHeight) / 2)
                                        width: line.stacked ? line.width : line.width - caps.width - 12
                                        text: line.modelData.what
                                        wrapMode: Text.Wrap
                                        color: Theme.fg
                                        font.family: Theme.sans
                                        font.pixelSize: 13
                                    }
                                    Row {
                                        id: caps
                                        anchors.right: parent.right
                                        y: line.stacked ? what.implicitHeight + 5 : Math.round((line.height - height) / 2)
                                        spacing: 3
                                        Repeater {
                                            model: line.modelData.keys
                                            Item {
                                                id: cap
                                                required property string modelData
                                                readonly property bool or: modelData === "|"
                                                width: or ? orText.implicitWidth + 8 : kbd.width
                                                height: kbd.height
                                                Kbd {
                                                    id: kbd
                                                    visible: !cap.or
                                                    text: cap.or ? "" : cap.modelData
                                                    size: 10
                                                    quiet: cap.modelData === "…"
                                                }
                                                Text {
                                                    id: orText
                                                    visible: cap.or
                                                    anchors.centerIn: parent
                                                    text: "or"
                                                    color: Theme.mutedFg
                                                    font.family: Theme.mono
                                                    font.pixelSize: 10
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
