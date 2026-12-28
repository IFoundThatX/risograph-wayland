import QtQuick
import qs.services
import qs.ui

// The title card an empty workspace shows: the box's stamps, its name and a
// case file in a tilted terminal panel, with the time on the box in the
// site's countdown cells beside it. A video's opening shot. Without a target,
// the masthead and where to start.
Item {
    id: root

    // What the bar leaves of the screen, and the width in it: a box known only
    // by an IPv6 address has a name wider than a small screen.
    property size place: Qt.size(1600, 900 - Theme.barHeight)
    readonly property real room: place.width - 2 * Theme.edge
    // How large it is set: made for 1600x900, readable at 720p. The sizes
    // follow in whole pixels; nothing is scaled as a picture, so its frames
    // and letters are as sharp as everywhere else.
    readonly property real unit: Math.max(0.75, Math.min(1.4, place.width / 1600, place.height / (900 - Theme.barHeight)))
    function u(v: real): int { return Math.round(v * unit); }

    implicitWidth: Target.active ? box.implicitWidth : intro.implicitWidth
    implicitHeight: Target.active ? box.implicitHeight : intro.implicitHeight

    // ── The box ───────────────────────────────────────────────────────────
    Column {
        id: box
        visible: Target.active
        spacing: Theme.gutter

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.gutter
            rotation: -Theme.tilt
            transform: Baseline {}

            component Tag: Stamp {
                size: root.u(15)
                padX: root.u(Theme.near)
                padY: root.u(Theme.near)
                spacing: root.u(Theme.near)
            }
            Tag {
                visible: Target.level !== ""
                text: Target.level
                star: true
                fill: Theme.levelColor(Target.level)
                ink: Theme.levelText(Target.level)
            }
            Tag {
                visible: Target.platform !== ""
                text: Target.platformName
                dot: Theme.platformColor(Target.platform)
            }
            // The flags as on the bar; root says both.
            Tag {
                visible: Target.ownUser > 0 && Target.ownRoot === 0
                text: "user"
                icon: "check"
                fill: Theme.cyan
                ink: Theme.stampInk
            }
            Tag {
                visible: Target.ownRoot > 0
                text: "rooted"
                icon: "crown"
                fill: Theme.red
                ink: Theme.redInk
            }
        }

        // Legible over any wallpaper: the name on a card strip, no wider than
        // what stands under it.
        Plate {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Target.name ? Target.name.charAt(0).toUpperCase() + Target.name.slice(1) : Target.ip
            size: root.u(92)
            room: file.width
        }

        Row {
            id: file
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.gutter

            // The case file: the site's tilted terminal panel.
            Sheet {
                id: tty
                readonly property int face: implicitHeight - Theme.elevLarge
                width: root.u(520)
                height: face
                rotation: Theme.tilt
                transform: Baseline {}
                fill: Theme.ink
                barSize: root.u(12)
                // A whole IPv6 address is longer than any name, and stands on
                // the card twice as it is.
                label: Target.title.length > 32 ? "case file" : "case file · " + Target.title

                Column {
                    id: lines
                    readonly property int keyWidth: root.u(92)
                    function fell(when: real, after: string): string {
                        return when > 0 ? "owned" + (after ? " in " + after : "") : "not yet";
                    }
                    width: parent.width
                    spacing: root.u(Theme.gutter)

                    Label {
                        text: "<font color='" + Theme.dotRed + "'>$</font> riso target"
                        textFormat: Text.StyledText
                        color: Theme.paper
                        opacity: 0.7
                        size: root.u(15)
                        font.family: Theme.mono
                        font.weight: Font.Normal
                    }
                    Repeater {
                        // USER in cyan and ROOT in red, as everywhere.
                        model: [
                            ["rhost", Target.ip, "", Theme.paper],
                            ["case", Target.caseDir ? Paths.tilde(Target.caseDir) : "—", "", Theme.paper],
                            ["lhost", Net.lhost || "offline", Net.iface, Theme.paper],
                            ["clock", Target.clock, Target.started > 0 ? "on the box" : "", Theme.paper],
                            ["user", lines.fell(Target.ownUser, Target.userTime), "", Target.ownUser > 0 ? Theme.dotCyan : Theme.termText],
                            ["root", lines.fell(Target.ownRoot, Target.rootTime), "", Target.ownRoot > 0 ? Theme.dotRed : Theme.termText]
                        ]
                        Row {
                            required property var modelData
                            Meta {
                                id: key
                                width: lines.keyWidth
                                text: modelData[0]
                                color: Theme.yellow
                                size: root.u(15)
                            }
                            // A long address or path is set smaller, its
                            // letters whole pixels wide still. If that is not
                            // enough it gives up its middle: the ~ and the
                            // box's folder stay.
                            Meta {
                                id: value
                                readonly property real most: lines.width - lines.keyWidth - (modelData[2] !== "" ? sub.implicitWidth : 0)
                                readonly property int cell: Math.floor(most / Math.max(1, text.length))
                                anchors.baseline: key.baseline
                                width: Math.min(implicitWidth, most)
                                text: modelData[1]
                                color: modelData[3]
                                caps: false
                                size: Math.max(Theme.sizeTiny, Math.min(root.u(15), Math.floor(cell / 0.6)))
                                elide: Text.ElideMiddle
                            }
                            Label {
                                id: sub
                                visible: modelData[2] !== ""
                                anchors.baseline: value.baseline
                                leftPadding: root.u(Theme.apart)
                                text: modelData[2]
                                color: Theme.termText
                                size: root.u(13)
                                font.family: Theme.mono
                                font.weight: Font.Normal
                            }
                        }
                    }
                }
            }

            // Time on the box: countdown cells, one over the other and
            // together as tall as the case file, alternately tilted. They
            // stand by its right side, which its turn has brought down.
            Column {
                id: cells
                visible: Target.started > 0
                y: Math.round(tty.width / 2 * Math.sin(Theme.tilt * Math.PI / 180))
                spacing: Theme.gutter
                // Both as wide as the wider: from 100 hours on, three figures.
                readonly property int widest: {
                    let most = 0;
                    for (let i = 0; i < units.count; i++)
                        most = Math.max(most, units.itemAt(i) ? units.itemAt(i).own : 0);
                    return most;
                }
                Repeater {
                    id: units
                    model: [
                        [String(Math.floor(Target.elapsed / 3600)).padStart(2, "0"), "hours"],
                        [String(Math.floor(Target.elapsed / 60) % 60).padStart(2, "0"), "minutes"]
                    ]
                    Raised {
                        required property var modelData
                        required property int index
                        // Its figures and a pad each side.
                        readonly property int own: Math.max(Math.ceil(digits.implicitWidth), Math.ceil(unitName.implicitWidth)) + 2 * (Theme.border + root.u(Theme.pad))
                        width: cells.widest
                        height: Math.floor((tty.face - parent.spacing + index) / 2)
                        rotation: index % 2 ? Theme.tilt : -Theme.tilt
                        fill: Theme.ink

                        Column {
                            anchors.centerIn: parent
                            spacing: root.u(Theme.gutter)
                            Label {
                                id: digits
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData[0]
                                color: Theme.dotYellow
                                size: root.u(52)
                                font.family: Theme.display
                                font.features: { "tnum": 1 }
                            }
                            Meta {
                                id: unitName
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData[1]
                                color: Theme.paper
                                size: root.u(12)
                            }
                        }
                    }
                }
            }
        }
    }

    // ── No target yet ─────────────────────────────────────────────────────
    Column {
        id: intro
        visible: !Target.active
        spacing: Theme.gutter

        // No wider than the card of a box with its clock: a long name is set
        // smaller, and what to do stays beside its keys. A short one stands in
        // the middle over them.
        Brand {
            id: masthead
            anchors.horizontalCenter: parent.horizontalCenter
            plate: true
            size: root.u(76)
            room: Math.min(root.room, root.u(640))
        }

        // .caption-box: a card with a thick yellow rule on the left, at least
        // as wide as the masthead above it. What to do stands at its left line and the
        // keys for it at its right one, as on the key sheet.
        Raised {
            id: start
            readonly property int rule: 6
            readonly property int inset: root.u(Theme.pad)
            // The rule covers the left border; the other sides pad from the
            // inside of theirs.
            readonly property int around: rule + 2 * inset + Theme.border
            width: Math.max(masthead.width, starts.widest + around)
            height: hints.implicitHeight + 2 * (inset + Theme.border)

            // The left end of a whole rounded one: see ui/Head.
            Item {
                width: start.rule
                height: start.height
                clip: true
                Rectangle {
                    width: 2 * Theme.radius
                    height: parent.height
                    radius: Theme.radius
                    color: Theme.yellow
                }
            }
            Column {
                id: hints
                x: start.rule + start.inset
                y: Theme.border + start.inset
                width: start.width - start.around
                spacing: root.u(Theme.gutter)

                Meta {
                    text: "No target yet"
                    size: root.u(12)
                    color: Theme.fg
                }
                Column {
                    id: starts
                    width: parent.width
                    spacing: root.u(Theme.apart)
                    readonly property real widest: {
                        let most = 0;
                        for (let i = 0; i < ways.count; i++)
                            most = Math.max(most, ways.itemAt(i) ? ways.itemAt(i).implicitWidth : 0);
                        return most;
                    }

                    Repeater {
                        id: ways
                        model: [
                            [["SUPER", "T"], "set the box: address, name, difficulty"],
                            [["SUPER", "ENTER"], "a terminal in its folder"],
                            [["SUPER", "SPACE"], "launch anything"],
                            [["SUPER", "F1"], "the key sheet"]
                        ]
                        Item {
                            required property var modelData
                            width: starts.width
                            height: caps.height
                            implicitWidth: what.width + root.u(Theme.pad) + caps.implicitWidth
                            Label {
                                id: what
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData[1]
                                size: root.u(15)
                                font.weight: Font.Medium
                            }
                            Kbd {
                                id: caps
                                anchors.right: parent.right
                                keys: modelData[0]
                                size: root.u(11)
                            }
                        }
                    }
                }
            }
        }
    }
}
