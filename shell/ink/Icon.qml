import QtQuick
import QtQuick.Shapes
import "Icons.js" as Icons

// A lucide icon: one stroked path on the 24px grid, scaled to `size`. The
// stroke scales with it, as an SVG would (2px at 24, 1.33px at 16).
Item {
    id: root

    property string name: "circle-alert"
    property color color: "black"
    property real size: 16
    property real stroke: 2

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: Icons.path(root.name) }
        }
    }
}
