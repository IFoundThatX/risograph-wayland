import QtQuick
import qs.services
import qs.ui

// A short message on a card of its own: a sign, what changed, and the value in
// yellow. An ink panel like the site's countdown cells.
Raised {
    id: root

    // How far it stands from the bottom of a screen so tall: in the middle of
    // what the desk's card leaves free there.
    function lift(height: int): int { return Math.max(Theme.edge, Math.round(height / 10) - 40); }

    opacity: Ui.carded ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }

    // Even, so the face centres on the screen to the pixel.
    width: 2 * Math.ceil(Math.max(300, row.implicitWidth + 2 * (Theme.border + Theme.pad)) / 2)
    height: words.implicitHeight + 2 * (Theme.border + Theme.pad)
    fill: Theme.ink

    // A level keeps room for its widest sign and for 100%: the card and its
    // cells stand still while the key is held.
    Icon {
        id: loud
        visible: false
        beside: true
        name: "volume-2"
        size: sign.size
    }
    TextMetrics {
        id: full
        font: said.font
        text: "100%"
    }

    // In the middle by what is drawn: from the sign to the end of the longer
    // line.
    Drawn { id: titleInk; word: head }
    Drawn { id: saidInk; word: said }
    Row {
        id: row
        readonly property real end: Math.max(titleInk.to, Ui.said.meter ? line.width : saidInk.to)
        x: Math.round((parent.width - width - sign.air + words.width - end) / 2)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gutter

        Icon {
            id: sign
            beside: true
            width: Ui.said.kind === "volume" ? loud.width : to - from
            anchors.verticalCenter: parent.verticalCenter
            name: Ui.said.icon
            size: 27
            color: Theme.dotYellow
        }

        Column {
            id: words
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.apart

            Meta {
                id: head
                text: Ui.said.title
                color: Theme.paper
                opacity: 0.8
            }
            Row {
                id: line
                spacing: Theme.gutter
                Label {
                    id: said
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.ceil(Ui.said.meter ? full.advanceWidth : implicitWidth)
                    visible: text !== ""
                    text: Ui.said.big
                    color: Theme.dotYellow
                    // The mono's capitals are taller: these are of one height.
                    size: Theme.sizeLarge - (Ui.said.kind === "copied" ? 2 : 0)
                    font.family: Ui.said.kind === "copied" ? Theme.mono : Theme.display
                    font.features: { "tnum": 1 }
                }
                // Twenty cells as tall as the figures, filled yellow up to
                // the level.
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Ui.said.meter
                    spacing: Theme.tight
                    Repeater {
                        model: 20
                        Rectangle {
                            required property int index
                            readonly property bool lit: index < Math.round(Ui.said.level / 5) && !Ui.said.muted
                            width: Theme.near
                            height: said.cap
                            radius: 1
                            color: lit ? Theme.dotYellow : "transparent"
                            border.width: 1.5
                            border.color: lit ? Theme.dotYellow : Theme.termDim
                        }
                    }
                }
            }
        }
    }
}
