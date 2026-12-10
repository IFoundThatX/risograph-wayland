import QtQuick
import qs.services
import qs.ui

// The persona on the bar: the masthead and its red tile (IFoundThat + the X
// stamp), tilted -3°, straightening the other way on hover, like the site's
// logo. A click opens the launcher.
Item {
    id: root

    implicitWidth: brand.implicitWidth
    implicitHeight: brand.implicitHeight

    Brand {
        id: brand
        size: 19
        tilt: area.containsMouse ? 3 : -3
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Ui.toggle("launcher")
    }
}
