import QtQuick
import qs.services
import qs.ui

// The box: address, name, platform, difficulty, then the flags and the
// tools that need it. Everything goes through `riso target`, which checks
// it, starts the clock and makes the case folder. Typing the whole thing
// in the address field works too: "10.10.11.42 inkblot htb hard".
Sheet {
    id: root

    label: "target · " + (Target.active ? Target.title : "no box yet")
    // The folder of the box in the fields, as riso will name it: it follows
    // the name while you type. In its own case, as on the key sheet.
    barItems: Meta {
        visible: text !== ""
        text: root.folder
        caps: false
        color: Theme.termText
    }

    property string platform: Target.platform
    property string level: Target.level
    property string error: ""

    // The rule riso uses to keep a box's platform and level: the same
    // name, or the same address with no other name.
    readonly property bool sameBox: {
        if (!Target.active) return false;
        const addr = ip.text.trim().split(/\s+/)[0], nm = name.text.trim();
        return (nm !== "" && Target.slug(nm) === Target.slug(Target.name))
            || (addr === Target.ip && (nm === "" || Target.name === ""));
    }
    readonly property string folder: {
        const nm = name.text.trim();
        const at = nm !== "" ? Target.slug(nm) : (sameBox ? Target.slug(Target.name) : "");
        return at === "" ? "" : Paths.tilde(Settings.get("CASES").replace(/\/+$/, "") + "/" + at);
    }
    readonly property var platforms: ["htb", "thm", "pg", "ctf"]
    readonly property var levels: ["easy", "medium", "hard", "insane"]

    // A caption over a control or a row of them. Every row takes the four
    // columns of the panel, so all begin and end on the same two lines.
    component Labeled: Column {
        property alias label: head.text
        property alias caption: head
        spacing: Theme.near
        Meta { id: head }
    }
    component Tool: Btn {
        small: true
        width: Theme.column
    }

    // riso reads the words after the address in any order, the last of a
    // kind winning, and knows every spelling of a platform. The fields and
    // chips go first, so what is typed after the address wins over them.
    function submit(): void {
        const typed = ip.text.trim(), words = typed.split(/\s+/);
        // Without a dot or a colon it is no address, and riso would take the
        // word for one of its commands: clear is not a box.
        if (!/[.:]/.test(words[0]) && words[0] !== "localhost") {
            error = typed ? "Not an address: " + typed : "An address first: 10.10.11.42 or box.htb";
            ip.focusField();
            return;
        }
        // A room called Mr Robot is Mr-Robot: a name is one word to riso.
        const given = [name.text.trim().replace(/\s+/g, "-"), platform, level].filter(w => w !== "");
        Riso.ask(["target", words[0]].concat(given, words.slice(1)), (ok, out) => {
            if (ok) Ui.close();
            // The panel has a button for what riso names a command for.
            else root.error = out ? (out[0].toUpperCase() + out.slice(1)).replace("riso target clear", "CLEAR") : "riso target failed";
        });
    }

    function act(args: var, close: bool): void {
        Riso.run(args);
        if (close) Ui.close();
    }

    onActiveFocusChanged: if (activeFocus) ip.focusField()

    Column {
        id: form
        width: parent.width
        spacing: Theme.pad

        // ── Address and name ──────────────────────────────────────────────
        // Tab goes through the fields, the chips and the buttons in order:
        // a text input is not in that chain unless it asks to be.
        Item {
            width: parent.width
            height: who.height

            Row {
                id: who
                spacing: Theme.gutter

                Labeled {
                    label: "rhost"
                    caption.opacity: root.error === "" ? 1 : 0
                    Field {
                        id: ip
                        width: Theme.span(2)
                        mono: true
                        icon: "target"
                        placeholder: "10.10.11.42"
                        invalid: root.error !== ""
                        input.focus: true
                        input.activeFocusOnTab: true
                        onAccepted: root.submit()
                        onTextChanged: root.error = ""
                    }
                }
                Labeled {
                    label: "name"
                    caption.opacity: root.error === "" || problem.width <= ip.width ? 1 : 0
                    Field {
                        id: name
                        width: Theme.span(2)
                        icon: "hash"
                        placeholder: "inkblot"
                        input.activeFocusOnTab: true
                        onAccepted: root.submit()
                    }
                }
            }
            // What is wrong, in the place of the caption, so that nothing moves
            // for it. A long one runs on over the other field.
            Meta {
                id: problem
                width: Math.min(Math.ceil(implicitWidth), parent.width)
                text: root.error
                caps: false
                color: Theme.red
            }
        }

        // ── Platform and difficulty ───────────────────────────────────────
        // riso keeps a box's platform and level when none is given, so
        // for the same box a chip only gives way to another; for a new
        // box, or none yet, a second click takes it back.
        Labeled {
            label: "platform"
            Row {
                spacing: Theme.gutter
                Repeater {
                    model: root.platforms
                    Choice {
                        required property string modelData
                        width: Theme.column
                        text: Theme.platformName(modelData)
                        dot: Theme.platformColor(modelData)
                        chosen: root.platform === modelData
                        onClicked: root.platform = chosen && !root.sameBox ? "" : modelData
                    }
                }
            }
        }
        Labeled {
            label: "difficulty"
            Row {
                spacing: Theme.gutter
                Repeater {
                    model: root.levels
                    Choice {
                        required property string modelData
                        width: Theme.column
                        text: modelData
                        star: true
                        chosen: root.level === modelData
                        chosenFill: Theme.levelColor(modelData)
                        chosenInk: Theme.levelText(modelData)
                        onClicked: root.level = chosen && !root.sameBox ? "" : modelData
                    }
                }
            }
        }

        // The buttons there are share the four columns; CLEAR is always the
        // last one.
        Row {
            id: doing
            readonly property bool back: Target.before !== ""
            spacing: Theme.gutter
            Btn {
                width: Theme.span(4 - (Target.active ? 1 : 0) - (doing.back ? (Target.active ? 1 : 2) : 0))
                text: Target.active ? "Update target" : "Set target"
                icon: "crosshair"
                variant: "default"
                key: "ENTER"
                enabled: !Riso.busy
                onClicked: root.submit()
            }
            // The box left last, by a slip or not: its clock and its flags.
            // When it is this same box, its clock is what one goes back to.
            Btn {
                visible: doing.back
                width: Theme.span(Target.active ? 1 : 2)
                over: "Back to"
                text: Target.beforeSame ? "the old clock" : Target.before
                icon: "history"
                onClicked: root.act(["target", "back", Target.before], true)
            }
            Btn {
                visible: Target.active
                width: Theme.column
                text: "Clear"
                icon: "x"
                onClicked: root.act(["target", "clear"], true)
            }
        }

        // ── With a box set ────────────────────────────────────────────────
        Dashes {
            visible: Target.active
            width: parent.width
        }

        Labeled {
            visible: Target.active
            label: "flags"
            Row {
                spacing: Theme.gutter
                Tool {
                    icon: Target.ownUser > 0 ? "check" : "flag"
                    caps: false
                    text: Target.userTime !== "" ? "USER IN " + Target.userTime : "USER OWNED"
                    onClicked: root.act(["target", "own", "user"], true)
                }
                Tool {
                    icon: Target.ownRoot > 0 ? "check" : "crown"
                    caps: false
                    text: Target.rootTime !== "" ? "ROOT IN " + Target.rootTime : "ROOT OWNED"
                    onClicked: root.act(["target", "own", "root"], true)
                }
                Tool {
                    icon: "rotate-ccw"
                    text: "Undo"
                    enabled: Target.ownUser > 0 || Target.ownRoot > 0
                    onClicked: root.act(["target", "own", "undo"], false)
                }
                // What user.txt and root.txt hold, in a terminal.
                Tool {
                    icon: "terminal"
                    text: "Show"
                    enabled: Target.name !== ""
                    onClicked: {
                        Riso.runHeld("riso flags " + Riso.folder(Target.caseDir));
                        Ui.close();
                    }
                }
            }
        }

        Labeled {
            visible: Target.active
            label: "tools"
            Row {
                spacing: Theme.gutter
                Tool {
                    icon: "server"
                    text: "Hosts"
                    // /etc/hosts needs an address: not for a box set as box.htb.
                    enabled: Target.name !== "" && Target.numeric
                    onClicked: {
                        Riso.runHeld("riso target hosts");
                        Ui.close();
                    }
                }
                Tool {
                    icon: "notebook-pen"
                    text: "Notes"
                    enabled: Target.name !== ""
                    onClicked: root.act(["notes"], true)
                }
                Tool {
                    icon: "folder-open"
                    text: "Folder"
                    enabled: Target.name !== ""
                    onClicked: root.act(["open", "files"], true)
                }
                Tool {
                    icon: "clipboard-copy"
                    text: "RHOST"
                    onClicked: root.act(["copy", "rhost"], true)
                }
            }
        }

        // Your end of it, and how long you have been on the box.
        Item {
            visible: Target.active
            width: parent.width
            height: mine.height

            Row {
                spacing: Theme.near
                Meta { id: mine; text: "lhost" }
                Meta {
                    text: Net.online ? Net.lhost : "offline"
                    color: Net.online ? Theme.fg : Theme.red
                    caps: false
                }
                Meta {
                    visible: Net.online
                    text: Net.iface + (Net.vpn ? " · vpn" : "")
                }
            }
            Row {
                visible: Target.started > 0
                anchors.right: parent.right
                spacing: Theme.near
                Meta { text: "on the box" }
                Meta {
                    text: Target.clock
                    color: Theme.fg
                    caps: false
                }
            }
        }
    }

    Component.onCompleted: {
        ip.text = Target.ip;
        name.text = Target.name;
    }
}
