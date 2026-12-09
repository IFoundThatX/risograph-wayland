import QtQuick
import qs.services

// Windows are the biggest panels on the desk: each gets the 6px hard
// shadow, cyan under the focused one (the site's focus ring). Drawn on
// the wallpaper, so it only shows in the gaps, the way a shadow should.
Item {
    id: root

    required property var layout

    visible: Settings.shadows && !layout.fullscreen

    Repeater {
        model: root.visible ? root.layout.windows : []

        Rectangle {
            required property var modelData
            x: modelData.x + Theme.elevLarge
            y: modelData.y + Theme.elevLarge
            width: modelData.width
            height: modelData.height
            color: modelData.focused ? Theme.cyan : Theme.line
        }
    }
}
