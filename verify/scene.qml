import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.ui
import qs.bar
import qs.desk
import qs.notices
import qs.panels

// What verify/centred.py measures: the shell's parts, its panels, the desk's
// card and a notice, drawn one after the other without a screen. Of each it
// leaves a picture and a list of what stands where. Never installed.
ShellRoot {
    id: root

    readonly property var screens: [[1280, 720], [1280, 800], [1366, 768], [1920, 1080], [2560, 1440]]
    readonly property string out: Quickshell.env("SCENE_OUT")
    readonly property string theme: Quickshell.env("SCENE_THEME")
    property var steps: []
    property int at: -1

    // ── What is drawn ─────────────────────────────────────────────────────
    readonly property var words: ["Set target", "Clear", "Open", "Later", "Update target", "Notes", "Folder", "RHOST", "BACK TO INKBLOT", "USER IN 33m", "ROOT IN 1h 10m", "+5 more", "Hosts", "Undo", "Show"]
    readonly property var icons: ["crosshair", "x", "history", "check", "flag", "crown", "terminal", "server", "notebook-pen", "folder-open", "clipboard-copy", "rotate-ccw", "bell"]
    readonly property var caps: ["SUPER", "SHIFT", "CTRL", "ALT", "ENTER", "SPACE", "ESC", "TAB", "PRTSC", "F1", "T", "L", "E", "R", "S", "W", "J", "1", "0", "-", ">", "/", "←", "→", "↑", "↓"]

    Component {
        id: buttons
        Grid {
            columns: 5
            spacing: Theme.gutter
            Repeater { model: root.words; Btn { required property string modelData; required property int index; text: modelData; caps: modelData[1] !== "S" && modelData[1] !== "O"; icon: index % 4 === 3 ? "" : root.icons[index % root.icons.length] } }
            Repeater { model: root.words; Btn { required property string modelData; required property int index; text: modelData; small: true; icon: index % 4 === 1 ? "" : root.icons[(index * 3) % root.icons.length] } }
            Repeater { model: root.words; Btn { required property string modelData; required property int index; width: Theme.column; small: index % 2 === 1; text: modelData; caps: false; icon: root.icons[(index * 5) % root.icons.length]; enabled: index % 5 !== 4 } }
            Repeater { model: root.words; Btn { required property string modelData; required property int index; width: Theme.span(1.5); text: modelData; variant: "default"; key: "ENTER"; icon: index % 3 === 2 ? "" : "crosshair" } }
        }
    }
    Component {
        id: chips
        Grid {
            columns: 6
            spacing: Theme.gutter
            Repeater { model: ["easy", "medium", "hard", "insane"]; Choice { required property string modelData; width: Theme.column; text: modelData; star: true } }
            Repeater { model: ["easy", "medium", "hard", "insane"]; Choice { required property string modelData; width: Theme.column; text: modelData; star: true; chosen: true; chosenFill: Theme.levelColor(modelData); chosenInk: Theme.levelText(modelData) } }
            Repeater { model: ["htb", "thm", "pg", "ctf"]; Choice { required property string modelData; width: Theme.column; text: Theme.platformName(modelData); dot: Theme.platformColor(modelData) } }
            Repeater { model: ["Title bars", "Shadows", "Desk card", "Motion", "Quiet", "Terminal theme"]; Choice { required property string modelData; required property int index; width: Theme.column; text: modelData; icon: ["panel-top", "layers", "flag", "sparkles", "bell-off", "terminal"][index]; chosen: index % 2 === 0; chosenFill: Theme.cyan; chosenInk: Theme.stampInk } }
            Repeater { model: ["hard", "rooted", "user", "caps lock", "access denied", "insane"]; Stamp { required property string modelData; required property int index; text: modelData; star: index % 5 === 0; icon: ["", "crown", "check", "arrow-up", "circle-alert", ""][index] } }
            Repeater { model: ["hard", "Hack The Box", "user", "rooted", "insane", "CTF"]; Stamp { required property string modelData; required property int index; text: modelData; size: 15 + 3 * (index % 3); padY: Theme.near; spacing: Theme.near; star: index % 4 === 0; dot: index === 1 || index === 5 ? Theme.platformColor("htb") : "transparent"; icon: index === 2 ? "check" : index === 3 ? "crown" : "" } }
        }
    }
    Component {
        id: keycaps
        Grid {
            columns: 14
            spacing: Theme.pad
            Repeater { model: root.caps; Kbd { required property string modelData; text: modelData } }
            Repeater { model: root.caps; Kbd { required property string modelData; text: modelData; size: Theme.sizeSmall } }
            Repeater { model: root.caps; Kbd { required property string modelData; text: modelData; size: 13; quiet: true } }
            Repeater { model: root.caps; Kbd { required property string modelData; text: modelData; size: 15 } }
        }
    }
    Component {
        id: tiles
        Grid {
            columns: 10
            spacing: Theme.pad
            Repeater { model: ["skull", "crosshair", "flag", "crown", "terminal", "camera", "monitor", "folder-open", "bell", "power"]; Tile { required property string modelData; icon: modelData } }
            Repeater { model: 5; Tile { required property int index; width: 27 + 13 * index; height: width; glyph: "X"; fill: Theme.red } }
        }
    }
    // The bar's chips: they read the box, the address and Quiet themselves.
    Component {
        id: bar
        Row {
            spacing: Theme.gutter
            Brand { mark: true; size: 19 }
            TargetChip {}
            Lhost {}
            Status {}
        }
    }
    // The box in less and less room, as the bar's ends leave it.
    Component {
        id: squeezed
        Column {
            spacing: Theme.gutter
            Repeater { model: 23; TargetChip { required property int index; room: 790 - 30 * index } }
        }
    }
    Component {
        id: fields
        Column {
            spacing: Theme.gutter
            Field { mono: true; icon: "target"; placeholder: "10.10.11.42"; hint: "ESC" }
            Field { mono: true; icon: "target"; text: "10.10.11.42"; invalid: true }
            Field { icon: "hash"; placeholder: "INKBLOT" }
            Field { text: "INKBLOT"; hint: "ENTER" }
        }
    }
    QtObject {
        id: message
        property int id: 1
        property int urgency: 1
        property string appName: "Firefox"
        property string appIcon: ""
        property string image: ""
        property string summary: "Download complete"
        property string body: "linpeas.sh"
        property var actions: [{ identifier: "open", text: "Open" }, { identifier: "later", text: "Later" }]
        property int expireTimeout: 0
        property real life: 0
        function expire(): void {}
        function dismiss(): void {}
    }
    Component {
        id: notice
        NoticeCard { width: 396; modelData: message }
    }

    // ── One after the other ───────────────────────────────────────────────
    function box(ip: string, name: string, platform: string, level: string, user: bool, rooted: bool): void {
        const now = Math.floor(Date.now() / 1000), start = ip === "" ? 0 : now - 4330;
        Object.assign(Target, { name: name, platform: platform, level: level, started: start, ownUser: user ? start + 1980 : 0, ownRoot: rooted ? start + 4200 : 0, caseDir: "/ctf/" + name, ip: ip });
    }
    function none(): void { box("", "", "", "", false, false); }
    function ink(): void { box("10.10.11.42", "inkblot", "htb", "hard", true, false); }

    Component.onCompleted: {
        Settings.values = Object.assign({}, Settings.defaults, { THEME: theme, MOTION: "off" });
        Walls.list = ["bone-skull", "blackbird", "duel", "enso", "halftone-sun", "jolly-roger", "kanbara-snow", "lake-suwa", "red-sky", "samurai-cliff", "sunset-peaks"].map(n => ({ name: n, path: Quickshell.env("SCENE_GREY") }));
        const list = [["parts-buttons", buttons], ["parts-chips", chips], ["parts-keycaps", keycaps], ["parts-tiles", tiles], ["parts-fields", fields]];
        const panel = (name, file, set, after, room) => list.push(["panel-" + name, "panels/" + file + ".qml", set || none, after || null, room || 640]);
        panel("target-none", "TargetPanel");
        panel("target-box", "TargetPanel", ink);
        panel("target-rooted", "TargetPanel", () => box("10.10.11.42", "inkblot", "htb", "hard", true, true));
        panel("target-error", "TargetPanel", ink, item => item.error = "An address first: 10.10.11.42 or box.htb");
        panel("target-back", "TargetPanel", () => { ink(); Target.boxes = [[String(Target.started), "10.10.11.7", "blackfield", "htb", "easy", String(Target.started - 600), "", "", ""]]; });
        panel("looks", "LooksPanel", () => Target.boxes = []);
        panel("looks-small", "LooksPanel", none, null, 520);
        panel("looks-mid", "LooksPanel", none, null, 688);
        panel("looks-high", "LooksPanel", none, null, 1360);
        panel("keys", "KeysPanel");
        // With groups of one's own: twelve, so many lines in each. Then three
        // with a line that is long, and one that has many keys besides.
        const mine = (counts, what, keys) => counts.map((lines, g) => Array.from({ length: lines }, (x, i) =>
            "## Group " + g + ": Thing " + i + what(i) + "\nbindsym $mod+" + keys(i) + "F" + g + i + " exec true\n").join("")).join("");
        panel("keys-own", "KeysPanel", none, item => item.parse(mine([3, 7, 5, 8, 6, 7, 5, 1, 1, 1, 1, 9], i => "", i => "")), 1360);
        panel("keys-long", "KeysPanel", none, item => item.parse(mine([6, 6, 6],
            i => i === 1 || i === 3 ? " in words that need more room than there is beside their keys" : "", i => i === 3 ? "Ctrl+Shift+Mod1+" : "")));
        panel("power", "PowerPanel");
        panel("launcher", "Launcher", ink);
        panel("launcher-typed", "Launcher", ink, item => item.query = "copy");
        panel("launcher-nothing", "Launcher", ink, item => item.query = "no such thing");
        for (const [width, height] of screens) {
            const card = (name, set) => list.push(["card-" + name + "-" + height, "desk/CaseCard.qml", set, item => item.place = Qt.size(width, height - Theme.barHeight), 0, height]);
            card("none", none);
            card("box", () => box("10.10.11.42", "inkblot", "htb", "hard", true, true));
            card("long", () => box("dead:beef:1234:5678:9abc:def0:1234:5678", "The-Longest-Box-Name-That-Fits32", "ctf", "insane", false, false));
            card("long-address", () => { box("2001:db8:1234:5678:9abc:def0:1234:5678", "", "", "", false, false); Target.started -= 432000; });
        }
        for (const [name, kind, label, value] of [["volume", "volume", "VOLUME", "65"], ["muted", "volume", "MUTED", "65"], ["theme", "theme", "DARK", ""], ["copied", "copied", "LHOST", "10.10.14.7"],
                ["saved", "copied", "SCREENSHOT", "~/ctf/inkblot/shots/20261226-151300.png"], ["address", "copied", "RHOST", "10.10.11.42"], ["target", "target", "TARGET CLEARED", ""], ["quiet", "toggle", "QUIET ON", ""], ["mic", "mic", "MIC", "muted"]])
            list.push(["message-" + name, "osd/Message.qml", none, item => Object.assign(item, { kind: kind, label: label, value: value })]);
        list.push(["bar-new", bar, () => box("10.10.11.42", "inkblot", "htb", "hard", false, false)]);
        list.push(["bar-bare", bar, () => { box("10.10.11.42", "inkblot", "", "", false, false); Target.started = 0; }]);
        list.push(["bar-box", bar, () => box("10.10.11.42", "inkblot", "htb", "hard", true, true)]);
        for (const [name, ip, title] of [["v6", "dead:beef:1234:5678:9abc:def0:1234:5678", ""], ["v6-named", "dead:beef::1000:7a5b", "inkblot"], ["long", "10.129.231.194", "The-Longest-Box-Name-That-Fits32"], ["short", "10.10.11.42", "inkblot"]])
            list.push(["bar-room-" + name, squeezed, () => box(ip, title, "htb", "medium", true, true)]);
        list.push(["bar-none", bar, () => { none(); Settings.values = Object.assign({}, Settings.values, { DND: "on" }); }]);
        list.push(["notice", notice, none]);
        list.push(["notice-long", notice, () => { message.appName = "An application with a name that is longer than its strip"; message.summary = "A summary that goes on for longer than a line of the card and so takes two"; message.body = "And a body of some lines, as a chat would send: the port is open, the service answers, and nobody has looked at it since the box came out.\nA second one."; }]);
        steps = list;
        next.start();
    }

    FloatingWindow {
        visible: true
        color: Theme.bg
        implicitWidth: 2560
        implicitHeight: 1440

        // Opaque, so that the picture has the colours a screen would.
        Rectangle {
            id: stage
            color: Theme.bg
            Loader {
                id: loader
                x: 16
                y: 16
            }
        }
    }

    Timer {
        id: next
        interval: 30
        onTriggered: {
            if (++root.at >= root.steps.length) return Qt.exit(0);
            const [, what, set] = root.steps[root.at];
            loader.sourceComponent = undefined;
            loader.source = "";
            if (set) set();
            if (typeof what === "string") loader.source = what;
            else loader.sourceComponent = what;
            if (!loader.item) { console.error("SCENE", root.steps[root.at][0], "did not load"); return Qt.exit(1); }
            const room = root.steps[root.at][4], after = root.steps[root.at][3];
            if (room) loader.item.room = room;
            if (after) after(loader.item);
            settle.start();
        }
    }
    // Places follow from sizes, a pass or two later.
    Timer {
        id: settle
        interval: 60
        onTriggered: {
            const name = root.steps[root.at][0], item = loader.item;
            const width = Math.ceil(item.width || item.implicitWidth) + 32, height = Math.ceil(item.height || item.implicitHeight) + 32;
            stage.width = width;
            stage.height = height;
            const kept = [];
            root.walk(loader, -1, 1, kept);
            store.path = root.out + "/" + name + ".json";
            // Where a message stands on each of the screens.
            const lifts = item.lift ? root.screens.map(s => [s[1], item.lift(s[1])]) : [];
            store.setText(JSON.stringify({ name: name, width: width, height: height, high: item.height || item.implicitHeight, room: root.steps[root.at][4] || 0, screen: root.steps[root.at][5] || 0, lifts: lifts, settled: item.settled || 0, items: kept }));
            stage.grabToImage(result => {
                result.saveToFile(root.out + "/" + name + ".ppm");
                next.start();
            });
        }
    }
    FileView {
        id: store
        blockWrites: true
        printErrors: false
    }

    // ── What stands where ─────────────────────────────────────────────────
    FontMetrics { id: face }

    function num(v: real): real { return Math.round(v * 1000) / 1000; }
    function walk(item: var, parent: int, alpha: real, kept: var): void {
        for (let i = 0; i < item.children.length; i++) {
            const c = item.children[i];
            if (!c.visible || c.opacity === 0) continue;
            const p = c.mapToItem(stage, 0, 0), q = c.mapToItem(stage, c.width, c.height), s = c.mapToItem(stage, c.width, 0);
            const type = String(c).match(/^([A-Za-z0-9]+?)(_QML.*)?\(/);
            const r = { i: kept.length, p: parent, t: type ? type[1] : "", x: num(p.x), y: num(p.y), x2: num(q.x), y2: num(q.y), a: num(alpha * c.opacity) };
            // A turned one: where it would stand if it were straight.
            if (Math.abs(s.y - p.y) > 0.01) {
                r.tilt = true;
                r.x = num((p.x + q.x - c.width) / 2);
                r.y = num((p.y + q.y - c.height) / 2);
                r.x2 = num(r.x + c.width);
                r.y2 = num(r.y + c.height);
            }
            if (c.clip) r.clip = true;
            if (type && type[1] === "TargetChip" && isFinite(c.room)) r.room = c.room;
            if (c.elev !== undefined && c.fill !== undefined && c.shift !== undefined)
                r.box = { border: c.border, radius: c.radius, shift: num(c.shift), elev: c.elev, solid: c.fill.a > 0.99 && c.opacity * alpha > 0.99 };
            if (c.text !== undefined && c.font !== undefined && c.contentWidth !== undefined && c.text !== "") {
                face.font = c.font;
                r.text = String(c.text);
                r.size = c.font.pixelSize;
                r.cap = num(face.tightBoundingRect("H").height);
                r.base = num(p.y + c.baselineOffset);
                r.end = num(p.x + (c.leftPadding || 0) + c.contentWidth - c.font.letterSpacing);
                r.lines = c.lineCount || 1;
                if (c.truncated) r.cut = true;
                if (c.font.capitalization === Font.AllUppercase) r.caps = true;
                if (c.name !== undefined && c.font.family === Theme.icons) r.icon = c.name;
            }
            kept.push(r);
            walk(c, r.i, r.a, kept);
        }
    }
}
