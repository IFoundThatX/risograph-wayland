import QtQuick
import qs.services

// Windows are the biggest panels on the desk: each gets the 6px hard
// shadow, cyan under the focused one (the site's focus ring). Drawn on
// the wallpaper, so it only shows in the gaps, the way a shadow should.
// Only those two strips are drawn, right and below: a window that closes
// goes at once while its shadow waits for the next look at the tree, and
// a whole slab would flash in its place.
Item {
    id: root

    required property var layout

    readonly property bool cast: Settings.shadows && !layout.fullscreen
    visible: cast

    Repeater {
        model: root.cast ? root.layout.windows : []

        Item {
            id: shadow
            required property var modelData
            readonly property int depth: Theme.elevLarge
            readonly property color ink: modelData.focused ? Theme.cyan : Theme.line
            x: modelData.x
            y: modelData.y
            width: modelData.width + depth
            height: modelData.height + depth

            Rectangle {
                x: shadow.modelData.width
                y: shadow.depth
                width: shadow.depth
                height: shadow.modelData.height
                color: shadow.ink
            }
            Rectangle {
                x: shadow.depth
                y: shadow.modelData.height
                width: Math.max(0, shadow.modelData.width - shadow.depth)
                height: shadow.depth
                color: shadow.ink
            }
        }
    }
}
