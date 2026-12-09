import QtQuick
import QtQuick.Shapes

// A comic starburst ("BAM!"), for what must not be missed.
Shape {
    id: root

    property int spikes: 12
    property real depth: 0.64          // inner radius, as a share of the outer
    property color fill: "red"
    property color edge: "black"
    property real rule: 2

    ShapePath {
        fillColor: root.fill
        strokeColor: root.edge
        strokeWidth: root.rule
        joinStyle: ShapePath.MiterJoin
        PathSvg { path: root.burst(root.width, root.height) }
    }

    function burst(w, h) {
        const cx = w / 2, cy = h / 2
        const rx = w / 2 - rule, ry = h / 2 - rule
        const n = spikes * 2
        let d = ""
        for (let i = 0; i < n; i++) {
            const a = -Math.PI / 2 + i * Math.PI / spikes
            // alternate spike lengths a little, as a hand-cut burst would
            const k = i % 2 === 0 ? (i % 4 === 0 ? 1 : 0.9) : depth
            d += (i === 0 ? "M" : "L") + (cx + Math.cos(a) * rx * k).toFixed(1) + " "
                 + (cy + Math.sin(a) * ry * k).toFixed(1)
        }
        return d + "Z"
    }
}
