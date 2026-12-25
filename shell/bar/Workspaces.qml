import QtQuick
import Quickshell
import Quickshell.I3
import qs.services
import qs.ui

// The site's nav tabs: the workspace on screen is raised (border and a 2px
// shadow), the others are flat and only tint on hover. Urgent is red.
Row {
    id: root

    required property string output
    // Less air around the numbers, and how wide all is without that: Bar.qml
    // decides.
    property bool tight: false
    readonly property real whole: {
        let sum = 0;
        for (let i = 0; i < tabs.count; i++) sum += tabs.itemAt(i) ? tabs.itemAt(i).full + spacing : 0;
        return sum - spacing;
    }

    spacing: 4

    readonly property var spaces: {
        const list = I3.workspaces.values.filter(w => w.monitor && w.monitor.name === root.output);
        return list.sort((a, b) => (a.number < 0 ? 1e6 : a.number) - (b.number < 0 ? 1e6 : b.number)
            || a.name.localeCompare(b.name));
    }

    Repeater {
        id: tabs
        model: root.spaces

        BarChip {
            id: tab

            required property var modelData
            readonly property bool current: modelData.active
            readonly property bool urgent: modelData.urgent && !current

            readonly property real full: Math.max(implicitHeight, Math.ceil(label.implicitWidth) + 22)

            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: root.tight ? Math.ceil(label.implicitWidth) + 12 : full
            lifted: false
            pressed: false
            elev: current ? Theme.elevSmall : 0
            border: current || urgent ? Theme.border : 0
            fill: urgent ? Theme.red : (current || hovered ? Theme.accent : "transparent")
            onClicked: modelData.activate()

            Text {
                id: label
                anchors.verticalCenter: parent.verticalCenter
                text: tab.modelData.name
                color: tab.urgent ? Theme.redInk : (tab.current ? Theme.fg : Theme.mutedFg)
                font.family: Theme.display
                font.pixelSize: 15
                font.weight: Font.Bold
                // Centred by its ink, not by the font's box: a lone figure
                // in a square tab shows it when the two differ (a 1 leans
                // right), whatever the font's metrics or the Qt version.
                transform: Translate {
                    x: Math.round(label.implicitWidth / 2 - (ink.tightBoundingRect.x + ink.tightBoundingRect.width / 2))
                    y: Math.round(label.implicitHeight / 2 - (label.baselineOffset + ink.tightBoundingRect.y + ink.tightBoundingRect.height / 2))
                }
                TextMetrics {
                    id: ink
                    font: label.font
                    text: label.text
                }
            }
        }
    }
}
