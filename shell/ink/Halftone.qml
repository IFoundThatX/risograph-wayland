import QtQuick
import qs.services

// A halftone field: the site's .halftone (1.4px dots on a 10px grid at half
// strength), tiled from a one-dot image. `role` names a theme role.
Image {
    property string role: "FG"
    property real strength: 0.5
    property real radius: 1.4
    property int step: 10

    fillMode: Image.Tile
    horizontalAlignment: Image.AlignLeft
    verticalAlignment: Image.AlignTop
    smooth: false
    cache: true
    source: Theme.dots(role, strength, radius, step)
}
