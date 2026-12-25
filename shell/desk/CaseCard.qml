import QtQuick
import qs.services
import qs.ui

// The title card an empty workspace shows: the box, its stamps and a case
// file in a tilted terminal panel, with the time on the box in the site's
// countdown cells. A video's opening shot. Without a target, the masthead
// and where to start.
Item {
    id: root

    // The width there is for the card, in its own pixels: a box known only by
    // an IPv6 address has a name wider than a small screen.
    property real room: Infinity

    implicitWidth: Target.active ? box.implicitWidth : intro.implicitWidth
    implicitHeight: Target.active ? box.implicitHeight : intro.implicitHeight

    // ── The box ───────────────────────────────────────────────────────────
    Column {
        id: box
        visible: Target.active
        spacing: Theme.gutter

        Row {
            spacing: Theme.gutter
            rotation: -Theme.tilt
            transform: Baseline {}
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
            // The flags as on the bar; root says both.
            Stamp {
                visible: Target.ownUser > 0 && Target.ownRoot === 0
                text: "user"
                icon: "check"
                size: 15
                fill: Theme.cyan
                ink: Theme.stampInk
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
            room: root.room
            padX: 28
            padY: 22
        }

        Row {
            spacing: Theme.gutter

            // The case file: the site's tilted terminal panel.
            Sheet {
                id: tty
                width: 520
                rotation: Theme.tilt
                transform: Baseline {}
                fill: Theme.ink
                label: "case file · " + Target.title

                Column {
                    id: lines
                    readonly property int keyWidth: 92
                    function fell(when: real, after: string): string {
                        return when > 0 ? "owned" + (after ? " in " + after : "") : "not yet";
                    }
                    width: parent.width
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
                                width: lines.keyWidth
                                text: modelData[0]
                                color: Theme.yellow
                                size: 15
                                tracking: 0.08
                            }
                            // A long case path gives up its middle and keeps
                            // the ~ and the box's folder.
                            Meta {
                                width: Math.min(implicitWidth, lines.width - lines.keyWidth - (sub.visible ? sub.implicitWidth : 0))
                                text: modelData[1]
                                color: modelData[3]
                                caps: false
                                size: 15
                                tracking: 0
                                elide: Text.ElideMiddle
                            }
                            Text {
                                id: sub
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

            // Time on the box: countdown cells, alternately tilted, centred
            // on the case file's face (the Sheet's height counts its shadow).
            Row {
                anchors.verticalCenter: tty.verticalCenter
                anchors.verticalCenterOffset: -Theme.elevLarge / 2
                visible: Target.started > 0
                spacing: Theme.gutter
                Repeater {
                    model: [
                        [String(Math.floor(Target.elapsed / 3600)).padStart(2, "0"), "hours"],
                        [String(Math.floor(Target.elapsed / 60) % 60).padStart(2, "0"), "minutes"]
                    ]
                    Raised {
                        required property var modelData
                        required property int index
                        // As wide as its figures and a pad each side: from
                        // 100 hours on, three figures.
                        width: Math.ceil(digits.implicitWidth) + 2 * Theme.pad
                        height: 112
                        rotation: index % 2 ? Theme.tilt : -Theme.tilt
                        fill: Theme.ink

                        // Centred by the ink, not the line boxes: the figures
                        // have the font's air above them, the capitals under
                        // them only the descent. Measured on a 0, so the
                        // cell's contents keep still as the figures change.
                        TextMetrics {
                            id: figure
                            text: "0"
                            font: digits.font
                        }
                        Column {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -Math.round((digits.baselineOffset + figure.tightBoundingRect.y - (unit.height - unit.baselineOffset)) / 2)
                            spacing: 6
                            Text {
                                id: digits
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData[0]
                                color: Theme.dotYellow
                                font.family: Theme.display
                                font.pixelSize: 52
                                font.weight: Font.Bold
                                font.features: { "tnum": 1 }
                            }
                            Meta {
                                id: unit
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData[1]
                                color: Theme.paper
                                size: 11
                                tracking: 0.1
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

        Brand {
            id: masthead
            plate: true
            size: 76
            room: root.room
        }

        // .caption-box: a card with a thick yellow rule on the left, as wide
        // as the masthead above it.
        Raised {
            id: start
            readonly property int rule: 6
            // The rule covers the left border; the other sides pad from the
            // inside of theirs.
            width: Math.max(masthead.width, rule + hints.implicitWidth + 2 * Theme.pad + Theme.border)
            height: hints.implicitHeight + 2 * (Theme.pad + Theme.border)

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
                y: Theme.border + Theme.pad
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
                        [["SUPER", "F1"], "the key sheet"]
                    ]
                    Row {
                        required property var modelData
                        spacing: 18
                        Kbd {
                            width: hints.capsWidth
                            keys: modelData[0]
                            size: 11
                            onImplicitWidthChanged: hints.capsWidth = Math.max(hints.capsWidth, implicitWidth)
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
