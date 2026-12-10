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

    property string platform: Target.platform
    property string level: Target.level
    property string error: ""

    readonly property var platforms: [["htb", "Hack The Box"], ["thm", "TryHackMe"], ["pg", "Proving Grounds"], ["ctf", "CTF"]]
    readonly property var levels: ["easy", "medium", "hard", "insane"]

    // "10.10.11.42 inkblot htb hard" in the address field fills the rest.
    function splitAddress(): void {
        const words = ip.text.trim().split(/\s+/);
        if (words.length < 2) return;
        ip.text = words[0];
        for (const w of words.slice(1)) {
            const k = w.toLowerCase();
            const p = { htb: "htb", hackthebox: "htb", thm: "thm", tryhackme: "thm", pg: "pg", offsec: "pg", ctf: "ctf" }[k];
            if (p) platform = p;
            else if (levels.indexOf(k) >= 0) level = k;
            else name.text = w;
        }
    }

    function submit(): void {
        splitAddress();
        const args = [ip.text.trim()];
        if (name.text.trim()) args.push(name.text.trim());
        if (platform) args.push(platform);
        if (level) args.push(level);
        if (!args[0]) {
            error = "An address first: 10.10.11.42 or box.htb";
            ip.focusField();
            return;
        }
        Riso.ask(["target"].concat(args), (ok, out) => {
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
        Row {
            width: parent.width
            spacing: 14

            Column {
                width: (parent.width - 14) * 0.55
                spacing: 7
                Meta { text: "rhost" }
                Field {
                    id: ip
                    width: parent.width
                    mono: true
                    icon: "target"
                    placeholder: "10.10.11.42"
                    invalid: root.error !== ""
                    input.focus: true
                    KeyNavigation.tab: name.input
                    onAccepted: root.submit()
                    onTextChanged: root.error = ""
                }
            }
            Column {
                width: (parent.width - 14) * 0.45
                spacing: 7
                Meta { text: "name" }
                Field {
                    id: name
                    width: parent.width
                    icon: "hash"
                    placeholder: "inkblot"
                    KeyNavigation.tab: ip.input
                    onAccepted: root.submit()
                }
            }
        }

        // ── Platform and difficulty ───────────────────────────────────────
        Column {
            spacing: 7
            Meta { text: "platform" }
            Row {
                spacing: 8
                Repeater {
                    model: root.platforms
                    Choice {
                        required property var modelData
                        text: modelData[1]
                        dot: Theme.platformColor(modelData[0])
                        chosen: root.platform === modelData[0]
                        onClicked: root.platform = chosen ? "" : modelData[0]
                    }
                }
            }
        }
        Column {
            spacing: 7
            Meta { text: "difficulty" }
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
                        onClicked: root.level = chosen ? "" : modelData
                    }
                }
            }
        }

        Text {
            visible: root.error !== ""
            width: parent.width
            text: root.error
            wrapMode: Text.Wrap
            color: Theme.red
            font.family: Theme.mono
            font.pixelSize: 12
            font.weight: Font.Bold
        }

        Row {
            spacing: 12
            Btn {
                text: Target.active ? "Update target" : "Set target"
                icon: "crosshair"
                variant: "default"
                key: "ENTER"
                enabled: !Riso.busy
                onClicked: root.submit()
            }
            Btn {
                visible: Target.active
                text: "Clear"
                icon: "x"
                onClicked: root.act(["target", "clear"], true)
            }
        }

        // ── With a box set ────────────────────────────────────────────────
        Rectangle {
            visible: Target.active
            width: parent.width
            height: 2
            color: "transparent"
            Row {
                spacing: 6
                Repeater {
                    model: Math.floor(root.width / 10)
                    Rectangle { width: 4; height: 2; color: Qt.rgba(Theme.line.r, Theme.line.g, Theme.line.b, 0.5) }
                }
            }
        }

        Column {
            visible: Target.active
            width: parent.width
            spacing: 10

            Row {
                width: parent.width
                spacing: 10
                Meta {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    text: "flags"
                }
                Btn {
                    small: true
                    icon: Target.ownUser > 0 ? "check" : "flag"
                    text: Target.ownUser > 0 && Target.started > 0 ? "User in " + Target.spoken(Target.ownUser - Target.started) : "User owned"
                    onClicked: root.act(["target", "own", "user"], true)
                }
                Btn {
                    small: true
                    icon: Target.ownRoot > 0 ? "check" : "crown"
                    text: Target.ownRoot > 0 && Target.started > 0 ? "Root in " + Target.spoken(Target.ownRoot - Target.started) : "Root owned"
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

            Row {
                width: parent.width
                spacing: 10
                Meta {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    text: "tools"
                }
                Btn {
                    small: true
                    icon: "server"
                    text: "Hosts"
                    enabled: Target.name !== ""
                    onClicked: root.act(["term", "--", "sh", "-c", "riso target hosts; printf '\\n\\033[2mEnter closes this window.\\033[0m '; read _"], true)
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
            }

            Row {
                spacing: 10
                Meta {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    text: "lhost"
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Net.online ? Net.lhost : "offline"
                    color: Net.online ? Theme.fg : Theme.red
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.weight: Font.Bold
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
