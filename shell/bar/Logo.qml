import QtQuick
import qs.services
import qs.ui

// The site's logo: a red tile with the skull, tilted -3°, straightening the
// other way on hover; then the masthead. A click opens the launcher.
Item {
    id: root

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row
        spacing: 11

        Tile {
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 30
            icon: "skull"
            iconSize: 17
            fill: Theme.red
            ink: Theme.onRed
            tilt: area.containsMouse ? 3 : -3
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Settings.masthead
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: 19
            font.weight: Font.Bold
            font.letterSpacing: -0.4
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.toggle("launcher")
    }
}
