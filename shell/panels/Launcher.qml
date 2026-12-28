import QtQuick
import Quickshell.Io
import qs.services
import qs.ui

// Apps, the desktop's own actions, and `>` to run a command in a terminal
// in the box's folder. The apps you open most come first.
Sheet {
    id: root

    label: "launch · apps, actions, > runs a command"
    settled: implicitHeight - Theme.elevLarge + (shown - Math.max(1, Math.min(shown, results.length))) * pitch

    // Eight rows, as far apart as the parts in them. A row's icon begins
    // where the field's does, its name under what is typed, and what kind it
    // is ends under the field's keycap: as far from one side as from the other.
    readonly property int shown: 8
    readonly property int tileSize: 32
    readonly property int rowHeight: tileSize + 2 * Theme.near
    readonly property int pitch: rowHeight + Theme.near
    readonly property int tileX: Theme.border + Theme.near
    readonly property int textX: tileX + tileSize + Theme.apart

    property string query: ""
    property int current: 0
    property var counts: ({})
    property string chosen: ""       // the id of the row you moved to
    property string listed: ""       // the query the list was made for

    readonly property bool runMode: query.replace(/^\s+/, "").startsWith(">")
    readonly property string runText: query.replace(/^\s+/, "").slice(1).trim()

    // ── Actions ───────────────────────────────────────────────────────────
    // Where riso puts a screenshot: the box's shots/ when there is a box
    // with a folder, else the SHOTS setting.
    readonly property string shotsTo: Target.caseDir ? "Into the box's shots/, and copied"
        : "Into " + Paths.tilde(Settings.get("SHOTS")) + ", and copied"
    readonly property var actions: [
        { id: "a:target", name: "Set the target", sub: "Address, name, platform, difficulty", icon: "crosshair", keys: "box rhost ip machine", run: () => Ui.open("target") },
        { id: "a:back", name: "Back to " + (Target.beforeSame ? "the old clock" : Target.before), sub: Target.before + ", " + Target.beforeClock + " on it" + (Target.last[6] ? ", with the times of its flags" : ""), icon: "history", keys: "box target last previous undo", when: () => Target.before !== "", run: () => Riso.run(["target", "back", Target.before]) },
        { id: "a:user", name: "User owned", sub: "Mark the user flag on " + (Target.title || "the box"), icon: "flag", keys: "flag pwn", when: () => Target.active, run: () => Riso.run(["target", "own", "user"]) },
        { id: "a:root", name: "Root owned", sub: "Mark the root flag on " + (Target.title || "the box"), icon: "crown", keys: "flag pwn", when: () => Target.active, run: () => Riso.run(["target", "own", "root"]) },
        { id: "a:flags", name: "Show the flags", sub: "user.txt and root.txt in " + Paths.tilde(Target.caseDir), icon: "terminal", keys: "flag user root txt", when: () => Target.caseDir !== "", run: () => Riso.runHeld("riso flags " + Riso.folder(Target.caseDir)) },
        { id: "a:lhost", name: "Copy LHOST", sub: Net.lhost ? Net.lhost + " · " + Net.iface : "No network address", icon: "clipboard-copy", keys: "ip vpn tun0 address", run: () => Riso.run(["copy", "lhost"]) },
        { id: "a:rhost", name: "Copy RHOST", sub: Target.ip || "No target set", icon: "clipboard", keys: "ip target address", when: () => Target.active, run: () => Riso.run(["copy", "rhost"]) },
        { id: "a:htb", name: "Hack The Box", sub: "Machines: start them, submit flags", icon: "box", keys: "htb machines spawn flag lab", run: () => Riso.run(["htb", "--window"]) },
        { id: "a:notes", name: "Case notes", sub: "notes.md, a writeup skeleton", icon: "notebook-pen", keys: "writeup markdown", when: () => Target.name !== "", run: () => Riso.run(["notes"]) },
        { id: "a:folder", name: "Case folder", sub: Target.caseDir ? Paths.tilde(Target.caseDir) : "", icon: "folder-open", keys: "files content nmap exploits scripts", when: () => Target.name !== "", run: () => Riso.run(["open", "files"]) },
        { id: "a:hosts", name: "Add the box to /etc/hosts", sub: "Asks for sudo in a terminal", icon: "server", keys: "dns vhost hosts", when: () => Target.name !== "" && Target.numeric, run: () => Riso.runHeld("riso target hosts") },
        { id: "a:shot", name: "Screenshot a region", sub: shotsTo, icon: "camera", keys: "capture print", run: () => Riso.run(["shot", "region"]) },
        { id: "a:shotw", name: "Screenshot a window", sub: shotsTo, icon: "app-window", keys: "capture print", run: () => Riso.run(["shot", "window"]) },
        { id: "a:shots", name: "Screenshot the screen", sub: shotsTo, icon: "monitor", keys: "capture print", run: () => Riso.run(["shot", "screen"]) },
        { id: "a:rec", name: Rec.recording ? "Stop recording" : "Record the screen", sub: Rec.recording ? "Recording since " + Qt.formatTime(new Date(Rec.started * 1000), "HH:mm") : "wf-recorder, x264, into " + Paths.tilde(Settings.get("VIDEOS")), icon: Rec.recording ? "circle-stop" : "circle-dot", keys: "video capture", run: () => Rec.toggle() },
        { id: "a:theme", name: Theme.dark ? "Light theme" : "Dark theme", sub: "The shell, sway, GTK and terminals", icon: Theme.dark ? "sun" : "moon", keys: "theme mode colour color", run: () => Riso.run(["theme", "toggle"]) },
        { id: "a:looks", name: "Looks", sub: "Wallpaper, title bars, shadows, motion", icon: "palette", keys: "wallpaper background", run: () => Ui.open("looks") },
        { id: "a:dnd", name: Settings.dnd ? "Quiet off" : "Quiet on", sub: "Hold notifications while recording", icon: Settings.dnd ? "bell" : "bell-off", keys: "dnd notifications", run: () => Riso.run(["dnd", "toggle"]) },
        { id: "a:keys", name: "Keys", sub: "The key sheet", icon: "keyboard", keys: "help shortcuts bindings", run: () => Ui.open("keys") },
        { id: "a:power", name: "Lock, log out, restart, shut down", sub: "The session panel", icon: "power", keys: "reboot shutdown poweroff logout exit lock", run: () => Ui.open("power") },
        { id: "a:restart", name: "Restart the shell", sub: "The bar, the desk and the panels", icon: "refresh-cw", keys: "reload quickshell", run: () => Riso.run(["restart"]) },
        { id: "a:doctor", name: "Check the desktop", sub: "riso doctor: tools, fonts, theme", icon: "scan", keys: "doctor diagnose", run: () => Riso.runHeld("riso doctor") }
    ]

    // ── Apps ──────────────────────────────────────────────────────────────
    readonly property var apps: Apps.list
        .map(e => ({
            id: "app:" + e.id,
            name: e.name,
            sub: e.genericName || e.comment || "",
            image: e.icon,
            keys: (e.keywords || []).join(" ") + " " + (e.comment || "") + " " + (e.categories || []).join(" "),
            entry: e
        }))

    function launch(item: var): void {
        if (!item) return;
        if (item.id.startsWith("app:") || item.id.startsWith("a:")) {
            const c = Object.assign({}, counts);
            c[item.id] = (c[item.id] || 0) + 1;
            counts = c;
            store.setText(JSON.stringify(c));
        }
        if (item.entry) {
            const e = item.entry;
            if (e.runInTerminal) Riso.run(["term", "--"].concat(e.command));
            else e.execute();
            Ui.close();
        } else if (item.id === "run") {
            Riso.run(["term", "--", "sh", "-c", "eval \"$1\"; exec \"${SHELL:-/bin/sh}\"", "sh", runText]);
            Ui.close();
        } else {
            // Actions that open another panel keep the window; the rest close it.
            const before = Ui.panel;
            item.run();
            if (Ui.panel === before) Ui.close();
        }
    }

    // Words start matches: "ter" is Terminal, not the end of "Writer" or
    // a path in a subtitle. Best first: the name, a word of the name, a
    // word of what it is (Foot is a "Terminal"), a keyword, the name's
    // middle, then its letters in order ("bsui" finds Burp Suite).
    function words(text: string): var {
        return fold(text).split(/[^a-z0-9+#]+/).filter(w => w !== "");
    }
    // Small letters without their accents: "imagenes" is Visor de imágenes.
    function fold(text: string): string {
        return text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
    }
    function score(q: string, item: var): real {
        const name = fold(item.name);
        // Not "short": Qt 6.8 still reserves that word, and the whole file
        // failed to load.
        const len = Math.min(name.length, 40);
        const hit = list => list.some(w => w.startsWith(q));
        let s = -1;
        if (name === q) s = 1000;
        else if (name.startsWith(q)) s = 900 - len;
        else if (hit(words(name))) s = 750 - len;
        else if (hit(words(item.sub))) s = 600 - len;
        else if (hit(words(item.keys))) s = 500 - len;
        else if (q.length > 2 && name.includes(q)) s = 400 - len;
        else if (q.length > 2) {
            let i = 0;
            for (const ch of name) if (ch === q[i]) i++;
            if (i === q.length) s = 100 - len;
        }
        if (s < 0) return s;
        return s + Math.min(counts[item.id] || 0, 30) * 12;
    }

    // The letters score() found, in red: the start of the text or of a word
    // in it, and in a name also its middle or its letters in order. "" when
    // the text is not what matched. As StyledText, the rest of it escaped.
    function marked(text: string, whole: bool): string {
        const q = fold(query.trim());
        if (q === "" || runMode) return "";
        // The folded letters, and where each one stands in the text.
        let folded = "";
        const at = [];
        for (let i = 0; i < text.length; i++) {
            const f = fold(text[i]);
            for (let j = 0; j < f.length; j++) at.push(i);
            folded += f;
        }
        let from = folded.indexOf(q);
        while (from > 0 && /[a-z0-9+#]/.test(folded[from - 1])) from = folded.indexOf(q, from + 1);
        if (from < 0 && whole && q.length > 2) from = folded.indexOf(q);
        const hits = {};
        if (from >= 0) {
            for (let i = 0; i < q.length; i++) hits[at[from + i]] = true;
        } else {
            if (!whole || q.length < 3) return "";
            let i = 0;
            for (let k = 0; k < folded.length && i < q.length; k++)
                if (folded[k] === q[i]) { hits[at[k]] = true; i++; }
            if (i < q.length) return "";
        }
        let out = "", open = false;
        for (let i = 0; i < text.length; i++) {
            const hit = hits[i] === true;
            if (hit !== open) out += hit ? "<font color='" + Theme.red + "'>" : "</font>";
            open = hit;
            out += { "&": "&amp;", "<": "&lt;", ">": "&gt;" }[text[i]] || text[i];
        }
        return open ? out + "</font>" : out;
    }

    readonly property var results: {
        if (runMode) {
            return runText === "" ? [] : [{ id: "run", name: runText, sub: "Run in a terminal in " + (Target.caseDir ? Paths.tilde(Target.caseDir) : "~"), icon: "terminal" }];
        }
        const avail = actions.filter(a => !a.when || a.when());
        const q = fold(query.trim());
        if (q === "") {
            // Every app, A to Z, under the six things you use most; the
            // actions after them (typing finds those first anyway).
            const used = apps.concat(avail).filter(i => (counts[i.id] || 0) > 0)
                .sort((a, b) => counts[b.id] - counts[a.id]).slice(0, 6);
            const rest = apps.filter(a => used.indexOf(a) < 0)
                .sort((a, b) => a.name.localeCompare(b.name));
            return used.concat(rest, avail.filter(a => used.indexOf(a) < 0));
        }
        return apps.concat(avail)
            .map(i => ({ item: i, s: score(q, i) }))
            .filter(r => r.s >= 0)
            .sort((a, b) => b.s - a.s || a.item.name.localeCompare(b.item.name))
            .slice(0, 40)
            .map(r => r.item);
    }
    // The list is also rebuilt while the query stays the same: Quickshell
    // reads the desktop entries again whenever a file appears in one of the
    // folders above them (your home, ~/.local/share, /usr), and an entry
    // you override in ~/.local/share/applications drops out for a moment.
    // The row you chose stays selected, and is found again when it comes
    // back; a new query starts again at the top.
    onResultsChanged: {
        const same = query === listed;
        listed = query;
        const keep = same ? results.findIndex(r => r.id === chosen) : -1;
        if (keep >= 0) {
            current = keep;
        } else if (same) {
            current = Math.max(0, Math.min(current, results.length - 1));
        } else {
            current = 0;
            chosen = "";
        }
        Qt.callLater(reveal);
    }

    function reveal(): void {
        list.positionViewAtIndex(current, ListView.Contain);
    }

    function move(by: int): void {
        if (results.length === 0) return;
        current = (current + by + results.length) % results.length;
        chosen = results[current].id;
        reveal();
    }

    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier;
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && event.key === Qt.Key_J) || (ctrl && event.key === Qt.Key_N)) {
            move(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && event.key === Qt.Key_K) || (ctrl && event.key === Qt.Key_P)) {
            move(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_PageDown) {
            move(Math.min(7, results.length - 1 - current));
            event.accepted = true;
        } else if (event.key === Qt.Key_PageUp) {
            move(-Math.min(7, current));
            event.accepted = true;
        }
    }

    onActiveFocusChanged: if (activeFocus) field.focusField()

    // A row's face stands in the middle of its pitch, so what is above and
    // below the list is a gutter from the faces.
    Column {
        width: parent.width
        spacing: Theme.gutter - Theme.tight

        Field {
            id: field
            width: parent.width
            icon: root.runMode ? "terminal" : "search"
            placeholder: "Search apps and actions, or > to run a command"
            hint: "ESC"
            iconX: root.tileX
            textX: root.textX
            input.focus: true
            // The list's keys come first: the field reads Ctrl+K as delete
            // to the end of the line.
            input.Keys.forwardTo: [root]
            onTextChanged: root.query = text
            onAccepted: root.launch(root.results[root.current])
        }

        // A row's shadow runs past the field's right edge: the list is
        // wider by it, so the clip keeps it.
        ListView {
            id: list
            visible: count > 0
            width: parent.width + Theme.elevSmall
            height: Math.min(root.shown, count) * root.pitch
            clip: true
            model: root.results
            currentIndex: root.current
            boundsBehavior: Flickable.StopAtBounds
            interactive: count > root.shown

            delegate: Item {
                id: row

                required property var modelData
                required property int index
                readonly property bool selected: index === root.current

                width: list.width - Theme.elevSmall
                height: root.pitch

                Raised {
                    y: Theme.tight
                    width: parent.width
                    height: root.rowHeight
                    elev: row.selected ? Theme.elevSmall : 0
                    border: row.selected ? Theme.border : 0
                    radius: Theme.radiusTile
                    fill: row.selected ? Theme.accent : (hover.hovered ? Theme.alpha(Theme.accent, 0.6) : "transparent")

                    HoverHandler {
                        id: hover
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        onTapped: {
                            root.current = row.index;
                            root.launch(row.modelData);
                        }
                    }

                    Raised {
                        id: tile
                        x: root.tileX
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.tileSize
                        height: root.tileSize
                        elev: 0
                        radius: Theme.radiusTile
                        fill: row.modelData.id === "run" ? Theme.term : Theme.card

                        // In the same frame as an action's sign: icons leave
                        // as much air around them as each one likes.
                        Image {
                            id: appIcon
                            readonly property bool there: row.modelData.entry !== undefined && status === Image.Ready
                            anchors.fill: parent
                            anchors.margins: Theme.border + Theme.hair
                            visible: there
                            source: row.modelData.entry && row.modelData.image ? Paths.iconUrl(row.modelData.image) : ""
                            sourceSize: Qt.size(64, 64)
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: !appIcon.there
                            name: row.modelData.icon || "app-window"
                            size: 18
                            color: row.modelData.id === "run" ? Theme.dotYellow : (row.selected ? Theme.red : Theme.fg)
                        }
                    }

                    Column {
                        x: root.textX
                        width: kind.x - Theme.apart - x
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.near

                        Label {
                            id: title
                            width: parent.width
                            readonly property string hit: root.marked(row.modelData.name, true)
                            text: hit || row.modelData.name
                            textFormat: hit ? Text.StyledText : Text.PlainText
                            elide: Text.ElideRight
                            font.family: row.modelData.id === "run" ? Theme.mono : Theme.sans
                            font.weight: Font.DemiBold
                        }
                        Label {
                            width: parent.width
                            visible: text !== ""
                            // Marked only when the name is not what matched.
                            readonly property string hit: title.hit ? "" : root.marked(row.modelData.sub, false)
                            text: hit || row.modelData.sub
                            textFormat: hit ? Text.StyledText : Text.PlainText
                            elide: Text.ElideRight
                            color: Theme.mutedFg
                            size: Theme.sizeSmall
                            font.weight: Font.Normal
                        }
                    }

                    Meta {
                        id: kind
                        anchors.right: parent.right
                        anchors.rightMargin: root.tileX      // in line with the field's ESC
                        anchors.verticalCenter: parent.verticalCenter
                        size: Theme.sizeTiny
                        text: row.modelData.entry ? (row.modelData.entry.runInTerminal ? "terminal" : "app")
                            : (row.modelData.id === "run" ? "enter" : "action")
                        color: row.selected ? Theme.fg : Theme.mutedFg
                    }
                }
            }
        }

        // Where the first row would be.
        Item {
            visible: list.count === 0
            width: parent.width
            height: root.pitch
            Meta {
                anchors.centerIn: parent
                text: root.runMode ? "Type a command" : "Nothing matches · > runs it as a command"
            }
        }

        // Faded while a key has nothing to do; its place stays.
        Hints {
            width: parent.width
            readonly property bool any: root.results.length > 0
            readonly property bool several: root.results.length > 1
            model: [
                [["↑ ↓"], "move", several],
                [["ENTER"], "open", any],
                [[">"], "run a command", !root.runMode],
                [["ESC"], "close"]
            ]
        }
    }

    FileView {
        id: store
        path: Paths.state + "/launches.json"
        printErrors: false
        blockLoading: true
        atomicWrites: true
    }

    Component.onCompleted: {
        try {
            const data = JSON.parse(store.text() || "{}");
            if (data && typeof data === "object") counts = data;
        } catch (e) {}
    }
}
