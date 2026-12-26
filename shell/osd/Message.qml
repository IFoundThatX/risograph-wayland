import QtQuick
import qs.services
import qs.ui

// A short message: a sign, what changed, and the value in yellow. An ink
// panel like the site's countdown cells.
Raised {
    id: root

    property string kind: ""
    property string label: ""
    property string value: ""

    // How far it stands from the bottom of a screen so tall: in the middle of
    // what the desk's card leaves free there.
    function lift(height: int): int { return Math.max(Theme.edge, Math.round(height / 10) - 40); }

    readonly property bool meter: kind === "volume" || kind === "brightness"
    // "QUIET ON", "TARGET CLEARED": what changed, then (the big line) how.
    readonly property bool stated: (kind === "toggle" || kind === "target") && value === ""
    readonly property int split: stated ? label.lastIndexOf(" ") : -1
    readonly property int level: Math.max(0, Math.min(100, parseInt(value) || 0))
    readonly property string icon: {
        switch (kind) {
        case "volume": return label === "MUTED" ? "volume-x" : (level < 34 ? "volume" : (level < 67 ? "volume-1" : "volume-2"));
        case "brightness": return "sun-medium";
        case "mic": return value === "muted" ? "mic-off" : "mic";
        case "theme": return label === "LIGHT" ? "sun" : "moon";
        case "copied": return "clipboard-copy";
        case "target": return "crosshair";
        case "toggle": return label.endsWith("ON") ? "bell-off" : "bell";
        }
        return "info";
    }
    readonly property string title: {
        switch (kind) {
        case "theme": return "theme";
        case "copied": return "copied · " + label;
        case "mic": return "microphone";
        }
        return split > 0 ? label.slice(0, split) : label;
    }
    readonly property string big: {
        switch (kind) {
        case "volume":
        case "brightness": return level + "%";
        case "theme": return label;
        case "mic": return value === "muted" ? "MUTED" : "LIVE";
        case "copied": return value;
        }
        return split > 0 ? label.slice(split + 1) : value;
    }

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
        readonly property real end: Math.max(titleInk.to, root.meter ? line.width : saidInk.to)
        x: Math.round((parent.width - width - sign.air + words.width - end) / 2)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gutter

        Icon {
            id: sign
            beside: true
            width: root.kind === "volume" ? loud.width : to - from
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: 27
            color: Theme.dotYellow
        }

        Column {
            id: words
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.apart

            Meta {
                id: head
                text: root.title
                color: Theme.paper
                opacity: 0.8
            }
            Row {
                id: line
                spacing: Theme.gutter
                Label {
                    id: said
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.ceil(root.meter ? full.advanceWidth : implicitWidth)
                    visible: text !== ""
                    text: root.big
                    color: Theme.dotYellow
                    // The mono's capitals are taller: these are of one height.
                    size: Theme.sizeLarge - (root.kind === "copied" ? 2 : 0)
                    font.family: root.kind === "copied" ? Theme.mono : Theme.display
                    font.features: { "tnum": 1 }
                }
                // Twenty cells as tall as the figures, filled yellow up to
                // the level.
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.meter
                    spacing: Theme.tight
                    Repeater {
                        model: 20
                        Rectangle {
                            required property int index
                            width: Theme.near
                            height: said.cap
                            radius: 1
                            color: index < Math.round(root.level / 5) && root.label !== "MUTED" ? Theme.dotYellow : "transparent"
                            border.width: 1.5
                            border.color: index < Math.round(root.level / 5) && root.label !== "MUTED" ? Theme.dotYellow : Theme.termDim
                        }
                    }
                }
            }
        }
    }
}
