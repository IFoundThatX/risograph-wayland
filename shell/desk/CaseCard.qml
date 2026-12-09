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
                ink: Theme.onRed
            }
        }

        Text {
            text: Target.name ? Target.name.charAt(0).toUpperCase() + Target.name.slice(1) : Target.ip
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: 92
            font.weight: Font.Bold
            font.letterSpacing: -2.5
            // Legible over any wallpaper: the name sits on a card strip.
            Rectangle {
                z: -1
                x: -18
                y: 8
                width: parent.width + 36
                height: parent.height - 10
                color: Theme.card
                border.width: Theme.border
                border.color: Theme.line
                radius: Theme.radius
                Rectangle {
                    z: -1
                    x: Theme.elevLarge
                    y: Theme.elevLarge
                    width: parent.width
                    height: parent.height
                    radius: parent.radius
                    color: Theme.line
                }
            }
        }

        Row {
            spacing: 34

            // The case file: the site's tilted terminal panel.
            Raised {
                id: tty
                width: 520
                height: lines.implicitHeight + 34 + 40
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
                    x: 24
                    y: 34 + Theme.borderLarge + 18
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
        spacing: 26

        Row {
            spacing: 22
            Tile {
                anchors.verticalCenter: parent.verticalCenter
                width: 78
                height: 78
                icon: "skull"
                iconSize: 46
                fill: Theme.red
                ink: Theme.onRed
                tilt: -3
                elev: Theme.elevMedium
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Settings.masthead
                color: Theme.fg
                font.family: Theme.display
                font.pixelSize: 76
                font.weight: Font.Bold
                font.letterSpacing: -2
                Rectangle {
                    z: -1
                    x: -16
                    y: 6
                    width: parent.width + 32
                    height: parent.height - 8
                    color: Theme.card
                    border.width: Theme.border
                    border.color: Theme.line
                    radius: Theme.radius
                    Rectangle {
                        z: -1
                        x: Theme.elevLarge
                        y: Theme.elevLarge
                        width: parent.width
                        height: parent.height
                        radius: parent.radius
                        color: Theme.line
                    }
                }
            }
        }

        // .caption-box: a card with a thick yellow rule on the left.
        Raised {
            width: hints.implicitWidth + 48
            height: hints.implicitHeight + 34
            Rectangle {
                x: 0
                width: 6
                height: parent.height
                color: Theme.yellow
                topLeftRadius: Theme.radius
                bottomLeftRadius: Theme.radius
            }
            Column {
                id: hints
                x: 30
                anchors.verticalCenter: parent.verticalCenter
                spacing: 11
                Meta {
                    text: "No target yet"
                    color: Theme.fg
                }
                Repeater {
                    model: [
                        [["SUPER", "T"], "set the box: address, name, difficulty"],
                        [["SUPER", "ENTER"], "a terminal in its folder"],
                        [["SUPER", "SPACE"], "launch anything"],
                        [["SUPER", "/"], "every key"]
                    ]
                    Row {
                        required property var modelData
                        spacing: 14
                        Row {
                            width: 128
                            spacing: 6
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
