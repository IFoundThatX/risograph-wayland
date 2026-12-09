import QtQuick
import qs.services

// The site's newsprint grain over a surface: fractal noise at 5% on paper,
// inverted at 3.5% on ink. Rendered once by riso-theme; absent, it is absent.
Image {
    fillMode: Image.Tile
    horizontalAlignment: Image.AlignLeft
    verticalAlignment: Image.AlignTop
    smooth: false
    cache: true
    asynchronous: true
    source: Theme.grain
    opacity: status === Image.Ready ? Theme.grainOpacity : 0
}
