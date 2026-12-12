import QtQuick
import qs.services
import qs.ui

// The title card an empty workspace shows: the box, its stamps and a case
// file in a tilted terminal panel, with the time on the box in the site's
// countdown cells. A video's opening shot. Without a target, the masthead
// and where to start.
Item {
    id: root

    implicitWidth: Target.active ? box.implicitWidth : intro.implicitWidth
    implicitHeight: Target.active ? box.implicitHeight : intro.implicitHeight

    // ── The box ───────────────────────────────────────────────────────────
    Column {
        id: box
        visible: Target.active
        spacing: 20

        Row {
            spacing: 12
            rotation: -Theme.tilt
            Stamp {
                visible: Target.level !== ""
                text: Target.level
                star: true
                size: 15
                fill: Theme.levelColor(Target.level)
                ink: Theme.levelText(Target.level)
            }
            Stamp {
                visible: Target.platform !== ""
                text: Target.platformName
                dot: Theme.platformColor(Target.platform)
                size: 15
            }
            Stamp {
                visible: Target.ownRoot > 0
                text: "rooted"
                icon: "crown"
                size: 15
                fill: Theme.red
                ink: Theme.redInk
            }
        }

        // Legible over any wallpaper: the name on a card strip.
        Plate {
            text: Target.name ? Target.name.charAt(0).toUpperCase() + Target.name.slice(1) : Target.ip
            size: 92
            tracking: -2.5
            padX: 28
            padY: 22
        }

        Row {
            spacing: 2 * Theme.gutter

            // The case file: the site's tilted terminal panel.
            Raised {
                id: tty
                width: 520
                height: lines.y + lines.implicitHeight + Theme.pad + Theme.borderLarge
                rotation: Theme.tilt
                elev: Theme.elevLarge
                border: Theme.borderLarge
                fill: Theme.ink

                TermBar {
                    inset: Theme.borderLarge
                    label: "case file · " + Target.title
                }

                Column {
                    id: lines
                    x: Theme.borderLarge + Theme.pad + 4
                    // The mono line box carries air above the capitals.
                    y: Theme.borderLarge + 34 + Theme.pad - 4
                    spacing: 9

                    Text {
                        text: "<font color='" + Theme.dotRed + "'>$</font> riso target"
                        textFormat: Text.StyledText
                        color: Theme.paper
                        opacity: 0.7
                        font.family: Theme.mono
                        font.pixelSize: 15
                    }
                    Repeater {
                        model: [
                            ["rhost", Target.ip, ""],
                            ["case", Target.caseDir ? Paths.tilde(Target.caseDir) : "—", ""],
                            ["lhost", Net.lhost || "offline", Net.iface],
                            ["clock", Target.clock, Target.started > 0 ? "on the box" : ""],
                            ["user", Target.userTime ? "owned in " + Target.userTime : "—", ""],
                            ["root", Target.rootTime ? "owned in " + Target.rootTime : "—", ""]
                        ]
                        Row {
                            required property var modelData
                            spacing: 0
                            Text {
                                width: 92
                                text: modelData[0]
                                color: Theme.yellow
                                font.family: Theme.mono
                                font.pixelSize: 15
                                font.weight: Font.Bold
                                font.capitalization: Font.AllUppercase
                                font.letterSpacing: 1.2
                            }
                            Text {
                                text: modelData[1]
                                color: modelData[1].startsWith("owned") ? Theme.dotCyan : Theme.paper
                                font.family: Theme.mono
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                            Text {
                                visible: modelData[2] !== ""
                                leftPadding: 12
                                text: modelData[2]
                                color: Theme.termText
                                font.family: Theme.mono
                                font.pixelSize: 13
                                topPadding: 2
                            }
                        }
                    }
                }
            }

            // Time on the box: countdown cells, alternately tilted.
            Row {
                anchors.verticalCenter: tty.verticalCenter
                visible: Target.started > 0
                spacing: 12
                Repeater {
                    model: [
                        [String(Math.floor(Target.elapsed / 3600)).padStart(2, "0"), "hours"],
                        [String(Math.floor(Target.elapsed / 60) % 60).padStart(2, "0"), "minutes"]
                    ]
                    Raised {
                        required property var modelData
                        required property int index
                        width: 104
                        height: 112
                        rotation: index % 2 ? Theme.tilt : -Theme.tilt
                        fill: Theme.ink
                        Column {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData[0]
                                color: Theme.dotYellow
                                font.family: Theme.display
                                font.pixelSize: 52
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData[1]
                                color: Theme.paper
                                font.family: Theme.mono
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                font.capitalization: Font.AllUppercase
                                font.letterSpacing: 10.5 * 0.1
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
        spacing: 28

        Brand {
            id: masthead
            plate: true
            size: 76
        }

        // .caption-box: a card with a thick yellow rule on the left, as wide
        // as the masthead above it.
        Raised {
            id: start
            readonly property int rule: 6
            width: Math.max(masthead.width, hints.implicitWidth + rule + 2 * Theme.pad)
            height: hints.implicitHeight + 2 * Theme.pad

            Rectangle {
                width: start.rule
                height: start.height
                color: Theme.yellow
                topLeftRadius: Theme.radius
                bottomLeftRadius: Theme.radius
            }
            Column {
                id: hints
                x: start.rule + Theme.pad
                y: Theme.pad
                spacing: 12
                // The keycaps line up in one column, as wide as the widest.
                property real capsWidth: 0

                Meta {
                    text: "No target yet"
                    color: Theme.fg
                    bottomPadding: 2
                }
                Repeater {
                    model: [
                        [["SUPER", "T"], "set the box: address, name, difficulty"],
                        [["SUPER", "ENTER"], "a terminal in its folder"],
                        [["SUPER", "SPACE"], "launch anything"],
                        [["SUPER", "F1"], "every key"]
                    ]
                    Row {
                        required property var modelData
                        spacing: 18
                        Row {
                            width: hints.capsWidth
                            spacing: 6
                            onImplicitWidthChanged: hints.capsWidth = Math.max(hints.capsWidth, implicitWidth)
                            Repeater {
                                model: modelData[0]
                                Kbd {
                                    required property string modelData
                                    text: modelData
                                }
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData[1]
                            color: Theme.fg
                            font.family: Theme.sans
                            font.pixelSize: 15
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }
}
