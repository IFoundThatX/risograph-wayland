import QtQuick
import Quickshell.Io
import qs.services
import qs.ui

// Every key binding, read from the installed keys.conf and then your
// ~/.config/sway/config.d/*.conf: a `## Group: What` line describes the
// bindsym under it, `##! Group: What = KEYS` a family, and `##! Group: What`
// is a caption beside the group's name.
Sheet {
    id: root

    label: "keys"
    // Wide enough that the longest lines stay beside their keys, and the
    // three columns come out in whole pixels; it still fits 1280.
    readonly property int colWidth: 388
    width: 3 * colWidth + 2 * Theme.gutter + 2 * inset
    // The path keeps its case: in the title's capitals it names a folder
    // that does not exist.
    barItems: Meta {
        text: "rebind in " + Paths.tilde(Paths.swayExtras)
        caps: false
        color: Theme.termText
    }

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
        const captions = {};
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
            m = line.match(/^##!\s*([^:]+):\s*(.+)$/);
            if (m) captions[m[1].trim()] = m[2].trim();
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
                byName[e.group] = { name: e.group, caption: captions[e.group] || "", rows: [] };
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

    // ── Three columns ─────────────────────────────────────────────────────
    // A group is a small panel: its name, and a line for each of its keys.
    readonly property int groupPad: Theme.border + Theme.pad
    readonly property int nameGap: Theme.pad
    readonly property int lineGap: Theme.near
    Meta { id: aName; visible: false }
    Kbd { id: aKey; visible: false; text: "T" }

    // How tall a column of groups stands, while none of its lines wraps.
    function tall(column: var): int {
        return column.reduce((sum, g) => sum + Theme.gutter + 2 * groupPad + aName.cap + nameGap - lineGap
            + g.rows.length * (aKey.implicitHeight + lineGap), -Theme.gutter);
    }

    // The groups over the columns, in the file's order in each, in the way
    // that leaves the longest the shortest, then the others the most even.
    // All the ways are tried, with the first group in the first column; with
    // more than nine groups (yours come after these seven) the tallest goes
    // first, each to the shortest column.
    function deal(list: var): var {
        const n = list.length;
        let best = [[], [], []], least = Infinity;
        for (let way = 0; way < (n > 9 ? 0 : Math.pow(3, n - 1)); way++) {
            const cols = [[], [], []];
            for (let i = 0, rest = way; i < n; i++) {
                cols[i === 0 ? 0 : rest % 3].push(list[i]);
                if (i > 0) rest = Math.floor(rest / 3);
            }
            const h = cols.map(tall), uneven = 4 * Math.max(...h) - Math.min(...h);
            if (uneven < least) {
                least = uneven;
                best = cols;
            }
        }
        if (n > 9) {
            for (const g of list.slice().sort((a, b) => b.rows.length - a.rows.length)) {
                const h = best.map(tall);
                best[h.indexOf(Math.min(...h))].push(g);
            }
            for (const col of best) col.sort((a, b) => list.indexOf(a) - list.indexOf(b));
        }
        // The column of an earlier group stands before that of a later one.
        const first = col => col.length > 0 ? list.indexOf(col[0]) : n;
        return best.sort((a, b) => first(a) - first(b));
    }

    // Each line with the gap over it: the same everywhere. What a column is
    // shorter than the longest goes under the names of its groups, so that all
    // three end together, unless that would be much; then it is left as it is.
    // The lower groups give way first: the lines of the first ones stand
    // beside each other.
    readonly property var columns: {
        const cols = deal(groups), longest = Math.max(...cols.map(tall));
        return cols.map(col => {
            const spare = longest - tall(col);
            const give = [col.slice(1), col].find(some => spare <= Theme.near * some.length) || [];
            return col.map(g => {
                const at = give.indexOf(g);
                const more = at < 0 ? 0 : Math.floor((at + 1) * spare / give.length) - Math.floor(at * spare / give.length);
                return { name: g.name, caption: g.caption, rows: g.rows.map((r, i) => ({ what: r.what, keys: r.keys, gap: i === 0 ? nameGap + more : lineGap })) };
            });
        });
    }

    Row {
        spacing: Theme.gutter

        Repeater {
            model: 3
            Column {
                id: col
                required property int index
                width: root.colWidth
                spacing: Theme.gutter

                Repeater {
                    model: root.columns[col.index]

                    Raised {
                        id: group
                        required property var modelData
                        width: col.width
                        height: rows.implicitHeight + 2 * root.groupPad

                        Column {
                            id: rows
                            x: root.groupPad
                            y: root.groupPad
                            width: parent.width - 2 * x

                            Meta {
                                text: group.modelData.name
                                color: Theme.red

                                Meta {
                                    x: rows.width - width
                                    width: Math.min(Math.ceil(implicitWidth), rows.width - parent.width - Theme.gutter)
                                    text: group.modelData.caption
                                }
                            }
                            Repeater {
                                model: group.modelData.rows
                                Item {
                                    id: line
                                    required property var modelData
                                    width: rows.width
                                    height: modelData.gap + inner.height

                                    // Long key sets go under their line rather
                                    // than squeeze it into a narrow column:
                                    // a line wraps only when it is long anyway.
                                    readonly property real room: width - caps.width - Theme.near
                                    readonly property bool stacked: natural.advanceWidth > room && room < width * 0.6

                                    TextMetrics {
                                        id: natural
                                        text: line.modelData.what
                                        font: what.font
                                    }
                                    Item {
                                        id: inner
                                        y: line.modelData.gap
                                        width: parent.width
                                        height: line.stacked ? what.y + what.height + Theme.near + caps.height
                                                             : what.height + air
                                        // What a keycap is taller than a line's
                                        // capitals: the room over and under
                                        // each line, one that wraps too.
                                        readonly property real air: caps.height - what.cap
                                        Label {
                                            id: what
                                            y: Math.round(inner.air / 2)
                                            width: line.stacked ? line.width : line.room
                                            text: line.modelData.what
                                            wrapMode: Text.Wrap
                                            lineHeight: 1.2
                                            font.weight: Font.Normal
                                        }
                                        Kbd {
                                            id: caps
                                            anchors.right: parent.right
                                            y: line.stacked ? parent.height - height : Math.round((parent.height - height) / 2)
                                            keys: line.modelData.keys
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
