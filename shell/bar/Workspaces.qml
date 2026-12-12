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

    spacing: 4

    readonly property var spaces: {
        const list = I3.workspaces.values.filter(w => w.monitor && w.monitor.name === root.output);
        return list.sort((a, b) => (a.number < 0 ? 1e6 : a.number) - (b.number < 0 ? 1e6 : b.number)
            || a.name.localeCompare(b.name));
    }

    Repeater {
        model: root.spaces

        Raised {
            id: tab

            required property var modelData
            readonly property bool current: modelData.active
            readonly property bool urgent: modelData.urgent && !current

            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(32, label.implicitWidth + 22)
            height: 30
            radius: Theme.radiusTile
            interactive: true
            lifted: false
            pressed: false
            elev: current ? Theme.elevSmall : 0
            border: current || urgent ? Theme.border : 0
            fill: urgent ? Theme.red : (current || hovered ? Theme.accent : "transparent")
            onClicked: modelData.activate()

            Text {
                id: label
                anchors.centerIn: parent
                text: tab.modelData.name
                color: tab.urgent ? Theme.redInk : (tab.current ? Theme.fg : Theme.mutedFg)
                font.family: Theme.display
                font.pixelSize: 15
                font.weight: Font.Bold
            }
        }
    }
}
