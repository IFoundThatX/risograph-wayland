import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.ui

// Apps, the desktop's own actions, and `>` to run a command in a terminal
// in the box's folder. The apps you open most come first.
Sheet {
    id: root

    label: "launch · apps, actions, > runs a command"
    width: 672

    property string query: ""
    property int current: 0
    property var counts: ({})
    property string chosen: ""       // the id of the row you moved to
    property string listed: ""       // the query the list was made for

    readonly property bool runMode: query.replace(/^\s+/, "").startsWith(">")
    readonly property string runText: query.replace(/^\s+/, "").slice(1).trim()

    // ── Actions ───────────────────────────────────────────────────────────
    function sh(script: string): var {
        // A terminal that runs a riso command and waits, so its output can
        // be read (sudo prompts, the doctor's report).
        return ["term", "--", "sh", "-c", script + "; printf '\\n\\033[2mEnter closes this window.\\033[0m '; read _"];
    }
    readonly property var actions: [
        { id: "a:target", name: "Set the target", sub: "Address, name, platform, difficulty", icon: "crosshair", keys: "box rhost ip machine", run: () => Ui.open("target") },
        { id: "a:user", name: "User owned", sub: "Mark the user flag on " + (Target.title || "the box"), icon: "flag", keys: "flag pwn", when: () => Target.active, run: () => Riso.run(["target", "own", "user"]) },
        { id: "a:root", name: "Root owned", sub: "Mark the root flag on " + (Target.title || "the box"), icon: "crown", keys: "flag pwn", when: () => Target.active, run: () => Riso.run(["target", "own", "root"]) },
        { id: "a:lhost", name: "Copy LHOST", sub: Net.lhost ? Net.lhost + " · " + Net.iface : "No network address", icon: "clipboard-copy", keys: "ip vpn tun0 address", run: () => Riso.run(["copy", "lhost"]) },
        { id: "a:rhost", name: "Copy RHOST", sub: Target.ip || "No target set", icon: "clipboard", keys: "ip target address", when: () => Target.active, run: () => Riso.run(["copy", "rhost"]) },
        { id: "a:htb", name: "Hack The Box", sub: "Machines: start them, submit flags", icon: "box", keys: "htb machines spawn flag lab", run: () => Riso.run(["htb", "--window"]) },
        { id: "a:notes", name: "Case notes", sub: "notes.md, a writeup skeleton", icon: "notebook-pen", keys: "writeup markdown", when: () => Target.name !== "", run: () => Riso.run(["notes"]) },
        { id: "a:folder", name: "Case folder", sub: Target.caseDir ? Paths.tilde(Target.caseDir) : "", icon: "folder-open", keys: "files content nmap exploits scripts", when: () => Target.name !== "", run: () => Riso.run(["open", "files"]) },
        { id: "a:hosts", name: "Add the box to /etc/hosts", sub: "Asks for sudo in a terminal", icon: "server", keys: "dns vhost hosts", when: () => Target.name !== "", run: () => Riso.run(sh("riso target hosts")) },
        { id: "a:shot", name: "Screenshot a region", sub: "Into the box's shots/, and copied", icon: "camera", keys: "capture print", run: () => Riso.run(["shot", "region"]) },
        { id: "a:shotw", name: "Screenshot a window", sub: "Into the box's shots/, and copied", icon: "app-window", keys: "capture print", run: () => Riso.run(["shot", "window"]) },
        { id: "a:shots", name: "Screenshot the screen", sub: "Into the box's shots/, and copied", icon: "monitor", keys: "capture print", run: () => Riso.run(["shot", "screen"]) },
        { id: "a:rec", name: Rec.recording ? "Stop recording" : "Record the screen", sub: Rec.recording ? "Recording since " + Qt.formatTime(new Date(Rec.started * 1000), "HH:mm") : "wf-recorder, x264, into ~/Videos", icon: Rec.recording ? "circle-stop" : "circle-dot", keys: "video capture", run: () => Rec.toggle() },
        { id: "a:theme", name: Theme.dark ? "Light theme" : "Dark theme", sub: "The shell, sway, GTK and terminals", icon: Theme.dark ? "sun" : "moon", keys: "theme mode colour color", run: () => Riso.run(["theme", "toggle"]) },
        { id: "a:looks", name: "Looks", sub: "Wallpaper, title bars, shadows, motion", icon: "palette", keys: "wallpaper background", run: () => Ui.open("looks") },
        { id: "a:dnd", name: Settings.dnd ? "Quiet off" : "Quiet on", sub: "Hold notifications while recording", icon: Settings.dnd ? "bell" : "bell-off", keys: "dnd notifications", run: () => Riso.run(["dnd", "toggle"]) },
        { id: "a:keys", name: "Keys", sub: "Every key binding", icon: "keyboard", keys: "help shortcuts bindings", run: () => Ui.open("keys") },
        { id: "a:power", name: "Lock, log out, restart, shut down", sub: "The session panel", icon: "power", keys: "reboot shutdown poweroff logout exit lock", run: () => Ui.open("power") },
        { id: "a:restart", name: "Restart the shell", sub: "The bar, the desk and the panels", icon: "refresh-cw", keys: "reload quickshell", run: () => Riso.run(["restart"]) },
        { id: "a:doctor", name: "Check the desktop", sub: "riso doctor: tools, fonts, theme", icon: "scan", keys: "doctor diagnose", run: () => Riso.run(sh("riso doctor")) }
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
        return text.toLowerCase().split(/[^a-z0-9+#]+/).filter(w => w !== "");
    }
    function score(q: string, item: var): real {
        const name = item.name.toLowerCase();
        const short = Math.min(name.length, 40);
        const hit = list => list.some(w => w.startsWith(q));
        let s = -1;
        if (name === q) s = 1000;
        else if (name.startsWith(q)) s = 900 - short;
        else if (hit(words(name))) s = 750 - short;
        else if (hit(words(item.sub))) s = 600 - short;
        else if (hit(words(item.keys))) s = 500 - short;
        else if (q.length > 2 && name.includes(q)) s = 400 - short;
        else if (q.length > 2) {
            let i = 0;
            for (const ch of name) if (ch === q[i]) i++;
            if (i === q.length) s = 100 - short;
        }
        if (s < 0) return s;
        return s + Math.min(counts[item.id] || 0, 30) * 12;
    }

    readonly property var results: {
        if (runMode) {
            return runText === "" ? [] : [{ id: "run", name: runText, sub: "Run in a terminal in " + (Target.caseDir ? Paths.tilde(Target.caseDir) : "~"), icon: "terminal" }];
        }
        const avail = actions.filter(a => !a.when || a.when());
        const q = query.trim().toLowerCase();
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

    Column {
        width: parent.width
        spacing: 16

        Field {
            id: field
            width: parent.width
            icon: root.runMode ? "terminal" : "search"
            placeholder: "Search apps and actions, or > to run a command"
            hint: "ESC"
            input.focus: true
            onTextChanged: root.query = text
            onAccepted: root.launch(root.results[root.current])
        }

        ListView {
            id: list
            width: parent.width
            height: Math.min(8, Math.max(1, count)) * 54
            clip: true
            model: root.results
            currentIndex: root.current
            boundsBehavior: Flickable.StopAtBounds
            interactive: count > 8

            delegate: Item {
                id: row

                required property var modelData
                required property int index
                readonly property bool selected: index === root.current

                width: list.width
                height: 54

                Raised {
                    anchors.fill: parent
                    anchors.topMargin: 3
                    anchors.bottomMargin: 5
                    anchors.rightMargin: Theme.elevSmall
                    elev: row.selected ? Theme.elevSmall : 0
                    border: row.selected ? Theme.border : 0
                    radius: Theme.radiusTile
                    fill: row.selected ? Theme.accent : (hover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6) : "transparent")

                    HoverHandler { id: hover }
                    TapHandler {
                        onTapped: {
                            root.current = row.index;
                            root.launch(row.modelData);
                        }
                    }

                    Raised {
                        id: tile
                        x: 9
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 32
                        elev: 0
                        radius: Theme.radiusTile
                        border: row.modelData.entry ? 0 : Theme.border
                        fill: row.modelData.entry ? "transparent" : (row.modelData.id === "run" ? Theme.term : Theme.card)

                        Image {
                            id: appIcon
                            anchors.fill: parent
                            visible: row.modelData.entry !== undefined && status === Image.Ready
                            source: row.modelData.entry && row.modelData.image ? Quickshell.iconPath(row.modelData.image, true) : ""
                            sourceSize: Qt.size(64, 64)
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: !appIcon.visible
                            name: row.modelData.icon || "app-window"
                            size: 17
                            color: row.modelData.id === "run" ? Theme.dotYellow : (row.selected ? Theme.red : Theme.fg)
                        }
                    }

                    Column {
                        anchors.left: tile.right
                        anchors.leftMargin: 13
                        anchors.right: kind.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: Theme.fg
                            font.family: row.modelData.id === "run" ? Theme.mono : Theme.sans
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: row.modelData.sub
                            elide: Text.ElideRight
                            color: Theme.mutedFg
                            font.family: Theme.sans
                            font.pixelSize: 12
                        }
                    }

                    Meta {
                        id: kind
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        size: 10
                        text: row.modelData.entry ? (row.modelData.entry.runInTerminal ? "terminal" : "app")
                            : (row.modelData.id === "run" ? "enter" : "action")
                        color: row.selected ? Theme.fg : Theme.mutedFg
                    }
                }
            }
        }

        Meta {
            visible: root.results.length === 0
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.runMode ? "Type a command" : "Nothing matches · > runs it as a command"
            bottomPadding: 6
        }

        // The keys, along the bottom like the site's caption line.
        Row {
            spacing: 18
            Repeater {
                model: [["↑ ↓", "move"], ["ENTER", "open"], [">", "run a command"], ["ESC", "close"]]
                Row {
                    required property var modelData
                    spacing: 7
                    Kbd {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData[0]
                        size: 10
                    }
                    Meta {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData[1]
                        size: 10
                    }
                }
            }
        }
    }

    FileView {
        id: store
        path: Paths.state + "/launches.json"
        printErrors: false
        blockLoading: true
        atomicWrites: true
    }

    // Text handed over while the launcher is already open (or closing).
    Connections {
        target: Ui
        function onLauncherSeedChanged() {
            if (Ui.launcherSeed === "") return;
            field.text = Ui.launcherSeed;
            Ui.launcherSeed = "";
        }
    }

    Component.onCompleted: {
        try {
            const data = JSON.parse(store.text() || "{}");
            if (data && typeof data === "object") counts = data;
        } catch (e) {}
        field.text = Ui.launcherSeed;
        Ui.launcherSeed = "";
    }
}
