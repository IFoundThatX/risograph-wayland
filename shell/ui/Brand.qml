import QtQuick
import qs.services

// The persona: the masthead (riso set MASTHEAD) with its stamp. A name that
// ends in X, like IFoundThatX, has that X stamped in the red tile, tilted
// like a rubber stamp, right after the rest of the name. Any other name
// follows the site's logo: the skull tile, then the name. As a mark (the
// bar's logo), only the tile: the X, or the skull for any other name.
Item {
    id: root

    property int size: 19              // the name's pixel size
    property bool plate: false         // the name on a card strip (the desk)
    property bool mark: false          // the tile alone, without the name
    property real tilt: -3
    property int gap: plate ? Theme.gutter : Math.round(size * 0.5)

    readonly property string name: Settings.masthead
    readonly property bool stamped: name.length > 1 && name.charAt(name.length - 1) === "X"
    readonly property string lead: stamped ? name.slice(0, -1) : name
    // The tile: as tall as the strip on the desk, a little over the capitals
    // on the bar.
    readonly property int tileSize: plate ? strip.height : Math.round(size * 1.55)

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row
        spacing: root.gap

        Tile {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.stamped
            width: root.tileSize
            height: root.tileSize
            icon: "skull"
            fill: Theme.red
            ink: Theme.redInk
            tilt: root.tilt
            elev: root.plate ? Theme.elevMedium : Theme.elevSmall
        }

        Plate {
            id: strip
            anchors.verticalCenter: parent.verticalCenter
            visible: root.plate && !root.mark
            text: root.lead
            size: root.size
            tracking: -root.size * 0.026
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.plate && !root.mark
            text: root.lead
            color: Theme.fg
            font.family: Theme.display
            font.pixelSize: root.size
            font.weight: Font.Bold
            font.letterSpacing: -root.size * 0.02
        }

        Tile {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.stamped
            width: root.tileSize
            height: root.tileSize
            glyph: "X"
            glyphSize: Math.round(root.size * (root.plate ? 1.0 : 1.15))
            fill: Theme.red
            ink: Theme.redInk
            tilt: root.tilt
            elev: root.plate ? Theme.elevMedium : Theme.elevSmall
        }
    }
}
