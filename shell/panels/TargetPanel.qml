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
    width: 612
    // The folder of the box in the fields, as riso will name it: it follows
    // the name while you type. In its own case, as on the key sheet.
    barItems: Meta {
        visible: text !== ""
        text: root.folder
        caps: false
        size: 11
        tracking: 0.08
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
    // How long a flag took. "Under a minute", twice, and Undo do not fit in
    // the row of the flags.
    function took(at: real): string {
        const seconds = at - Target.started;
        return seconds < 60 ? "<1 min" : Target.spoken(seconds);
    }
    readonly property var platforms: ["htb", "thm", "pg", "ctf"]
    readonly property var levels: ["easy", "medium", "hard", "insane"]

    // A caption over a control, and one before a row of them.
    component Labeled: Column {
        property alias label: head.text
        spacing: 7
        Meta { id: head }
    }
    component LabeledRow: Row {
        property alias label: tag.text
        spacing: 10
        Meta {
            id: tag
            anchors.verticalCenter: parent.verticalCenter
            width: 60
        }
    }

    // riso reads the words after the address in any order, the last of a
    // kind winning, and knows every spelling of a platform. The fields and
    // chips go first, so what is typed after the address wins over them.
    function submit(): void {
        const words = ip.text.trim().split(/\s+/);
        if (!words[0]) {
            error = "An address first: 10.10.11.42 or box.htb";
            ip.focusField();
            return;
        }
        // A room called Mr Robot is Mr-Robot: a name is one word to riso.
        const given = [name.text.trim().replace(/\s+/g, "-"), platform, level].filter(w => w !== "");
        Riso.ask(["target", words[0]].concat(given, words.slice(1)), (ok, out) => {
            if (ok) Ui.close();
            else root.error = out || "riso target failed";
        });
    }

    function act(args: var, close: bool): void {
        Riso.run(args);
        if (close) Ui.close();
    }

    onActiveFocusChanged: if (activeFocus) ip.focusField()

    Column {
        width: parent.width
        spacing: 16

        // ── Address and name ──────────────────────────────────────────────
        // Tab goes through the fields, the chips and the buttons in order:
        // a text input is not in that chain unless it asks to be.
        Row {
            id: fields
            width: parent.width
            spacing: Theme.gutter
            // The address takes the larger share, in whole pixels.
            readonly property int addressWidth: Math.round((width - spacing) * 0.55)

            Labeled {
                width: fields.addressWidth
                label: "rhost"
                Field {
                    id: ip
                    width: parent.width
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
                width: fields.width - fields.spacing - fields.addressWidth
                label: "name"
                Field {
                    id: name
                    width: parent.width
                    icon: "hash"
                    placeholder: "inkblot"
                    input.activeFocusOnTab: true
                    onAccepted: root.submit()
                }
            }
        }

        // ── Platform and difficulty ───────────────────────────────────────
        // riso keeps a box's platform and level when none is given, so
        // for the same box a chip only gives way to another; for a new
        // box, or none yet, a second click takes it back.
        Labeled {
            label: "platform"
            Row {
                spacing: 8
                Repeater {
                    model: root.platforms
                    Choice {
                        required property string modelData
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
                spacing: 8
                Repeater {
                    model: root.levels
                    Choice {
                        required property string modelData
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

        Meta {
            visible: root.error !== ""
            width: parent.width
            text: root.error
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Theme.red
            caps: false
            size: 12
            tracking: 0
        }

        Row {
            id: doing
            width: parent.width
            spacing: 12
            Btn {
                id: setBtn
                text: Target.active ? "Update target" : "Set target"
                icon: "crosshair"
                variant: "default"
                key: "ENTER"
                enabled: !Riso.busy
                onClicked: root.submit()
            }
            Btn {
                id: clearBtn
                visible: Target.active
                text: "Clear"
                icon: "x"
                onClicked: root.act(["target", "clear"], true)
            }
            // The box left last, by a slip or not: its clock and its flags.
            Btn {
                visible: text !== ""
                text: Target.beforeText
                icon: "history"
                most: doing.width - setBtn.width - doing.spacing - (clearBtn.visible ? clearBtn.width + doing.spacing : 0)
                onClicked: root.act(["target", "back"], true)
            }
        }

        // ── With a box set ────────────────────────────────────────────────
        Item {
            id: rule
            visible: Target.active
            width: parent.width
            height: 2
            Row {
                spacing: 6
                Repeater {
                    // As many 4px dashes as the rule holds, 6px apart.
                    model: Math.floor((rule.width + 6) / 10)
                    Rectangle { width: 4; height: 2; color: Theme.alpha(Theme.line, 0.5) }
                }
            }
        }

        Column {
            visible: Target.active
            width: parent.width
            spacing: 10

            LabeledRow {
                width: parent.width
                label: "flags"
                Btn {
                    small: true
                    icon: Target.ownUser > 0 ? "check" : "flag"
                    text: Target.ownUser > 0 && Target.started > 0 ? "User in " + root.took(Target.ownUser) : "User owned"
                    onClicked: root.act(["target", "own", "user"], true)
                }
                Btn {
                    small: true
                    icon: Target.ownRoot > 0 ? "check" : "crown"
                    text: Target.ownRoot > 0 && Target.started > 0 ? "Root in " + root.took(Target.ownRoot) : "Root owned"
                    onClicked: root.act(["target", "own", "root"], true)
                }
                Btn {
                    small: true
                    visible: Target.ownUser > 0 || Target.ownRoot > 0
                    icon: "rotate-ccw"
                    text: "Undo"
                    onClicked: root.act(["target", "own", "undo"], false)
                }
            }

            LabeledRow {
                width: parent.width
                label: "tools"
                Btn {
                    small: true
                    icon: "server"
                    text: "Hosts"
                    // /etc/hosts needs an address: not for a box set as box.htb.
                    enabled: Target.name !== "" && Target.numeric
                    onClicked: {
                        Riso.runHeld("riso target hosts");
                        Ui.close();
                    }
                }
                Btn {
                    small: true
                    icon: "notebook-pen"
                    text: "Notes"
                    enabled: Target.name !== ""
                    onClicked: root.act(["notes"], true)
                }
                Btn {
                    small: true
                    icon: "folder-open"
                    text: "Folder"
                    enabled: Target.name !== ""
                    onClicked: root.act(["open", "files"], true)
                }
                Btn {
                    small: true
                    icon: "clipboard-copy"
                    text: "RHOST"
                    onClicked: root.act(["copy", "rhost"], false)
                }
                // What user.txt and root.txt hold, in a terminal.
                Btn {
                    small: true
                    icon: "terminal"
                    text: "Flags"
                    enabled: Target.name !== ""
                    onClicked: {
                        Riso.runHeld("riso flags");
                        Ui.close();
                    }
                }
            }

            LabeledRow {
                label: "lhost"
                Meta {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Net.online ? Net.lhost : "offline"
                    color: Net.online ? Theme.fg : Theme.red
                    caps: false
                    size: 14
                    tracking: 0
                }
                Meta {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Net.online
                    text: Net.iface + (Net.vpn ? " · vpn" : "")
                }
                Meta {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Target.started > 0
                    leftPadding: 14
                    caps: false
                    text: "ON THE BOX " + Target.clock
                }
            }
        }
    }

    Component.onCompleted: {
        ip.text = Target.ip;
        name.text = Target.name;
    }
}
