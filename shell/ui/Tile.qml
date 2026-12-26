import QtQuick
import qs.services

// .icon-tile: a square, raised, slightly tilted, an icon in the middle (the
// launcher's action icons, the skull of the site's logo), or a letter in the
// display face (the X of IFoundThatX).
Raised {
    id: root

    property string icon: ""
    property string glyph: ""
    property color ink: Theme.fg
    property real iconSize: Math.round(width * 0.56)
    property int glyphSize: Math.round(height * 0.78)
    property real tilt: 0

    elev: Theme.elevSmall
    radius: Theme.radiusTile
    rotation: tilt
    implicitWidth: 36
    implicitHeight: 36

    Icon {
        anchors.centerIn: parent
        visible: root.glyph === ""
        name: root.icon
        size: root.iconSize
        color: root.ink
    }

    // A letter is centred by its ink, not its line box: an X has no
    // descender to balance the font's descent.
    TextMetrics {
        id: ink
        text: root.glyph
        font: letter.font
    }
    Text {
        id: letter
        visible: root.glyph !== ""
        x: Math.round((root.width - ink.tightBoundingRect.width) / 2 - ink.tightBoundingRect.x)
        y: Math.round((root.height - ink.tightBoundingRect.height) / 2 - (baselineOffset + ink.tightBoundingRect.y))
        text: root.glyph
        color: root.ink
        font.family: Theme.display
        font.pixelSize: root.glyphSize
        font.weight: Theme.bold
    }

    Behavior on rotation { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
}
