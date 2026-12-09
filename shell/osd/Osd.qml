import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.ui

// Short messages at the bottom of the focused screen: volume, a copied
// address, the theme. An ink panel like the site's countdown cells, with
// the value in yellow. Never takes the pointer or the keyboard.
PanelWindow {
    id: root

    property string kind: ""
    property string label: ""
    property string value: ""
    property bool shown: false

    readonly property bool meter: kind === "volume" || kind === "brightness"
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
        return label;
    }
    readonly property string big: {
        switch (kind) {
        case "volume":
        case "brightness": return level + "%";
        case "theme": return label;
        case "mic": return value === "muted" ? "MUTED" : "LIVE";
        case "copied": return value;
        }
        return value;
    }

    function show(k: string, l: string, v: string): void {
        kind = k;
        label = l;
        value = v;
        shown = true;
        hide.restart();
    }

    Connections {
        target: Ui
        function onOsd(k, l, v) {
            if (k !== "owned") root.show(k, l, v);
        }
    }

    Timer {
        id: hide
        interval: 1600
        onTriggered: root.shown = false
    }

    screen: Ui.focusedScreen
    visible: shown || card.opacity > 0
    anchors.bottom: true
    margins.bottom: 72
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: card.width + Theme.elevMedium + 8
    implicitHeight: card.height + Theme.elevMedium + 8
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "risograph-osd"
    WlrLayershell.layer: WlrLayer.Overlay

    Raised {
        id: card
        x: 2
        y: 2
        width: Math.max(300, row.implicitWidth + 40)
        height: 74
        fill: Theme.ink
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: 20
            spacing: 16

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.icon
                size: 26
                color: Theme.dotYellow
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Text {
                    text: root.title
                    color: Theme.paper
                    opacity: 0.8
                    font.family: Theme.mono
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 11 * 0.1
                }
                Row {
                    spacing: 14
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== ""
                        text: root.big
                        color: Theme.dotYellow
                        font.family: root.kind === "copied" ? Theme.mono : Theme.display
                        font.pixelSize: root.kind === "copied" ? 20 : 24
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    // Twenty cells, filled yellow up to the level.
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.meter
                        spacing: 3
                        Repeater {
                            model: 20
                            Rectangle {
                                required property int index
                                width: 7
                                height: 16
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
}
