import QtQuick
import qs.services
import qs.ui

// The look: dark or light, the wallpaper for this theme, and the details
// (title bars, window shadows, the desk's title card, motion, the
// terminal palette, Quiet). Each change runs `riso`, so the files and the
// rest of the desktop follow.
Sheet {
    id: root

    label: "looks · " + Settings.theme + " · " + Walls.name
    width: columns * tileWidth + (columns - 1) * Theme.gutter + 2 * inset

    // The wallpapers four across, a gutter apart both ways, face to face;
    // a theme swatch is as wide as a tile.
    readonly property int columns: 4
    readonly property int tileWidth: 168
    readonly property int tileHeight: 95

    property int current: Math.max(0, Walls.list.findIndex(w => w.name === Walls.name))

    Component.onCompleted: Walls.refresh()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_T) { Riso.run(["theme", "toggle"]); event.accepted = true; return; }
        const n = Walls.list.length;
        if (n === 0) return;
        let next = current;
        // Up and down only ever move a row: on the first or last row they
        // stay put, and down into a shorter last row lands on its end.
        const row = Math.floor(current / columns), rows = Math.ceil(n / columns);
        if (event.key === Qt.Key_Right || event.key === Qt.Key_L) next = (current + 1) % n;
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) next = (current + n - 1) % n;
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) next = row < rows - 1 ? Math.min(n - 1, current + columns) : current;
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) next = row > 0 ? current - columns : current;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { pick(current); event.accepted = true; return; }
        else return;
        current = next;
        grid.positionViewAtIndex(next, GridView.Contain);
        event.accepted = true;
    }

    function pick(i: int): void {
        const w = Walls.list[i];
        if (w) Riso.run(["wall", w.name]);
    }

    Column {
        width: parent.width
        spacing: 18

        // ── Theme ─────────────────────────────────────────────────────────
        Row {
            spacing: Theme.gutter
            Repeater {
                // Each theme in its own colours, read from its file as the
                // shell reads the live one: yours in ~/.config/risograph/themes
                // first, then the installed one. The colours here, by the
                // same keys, are for when neither can be read.
                model: [
                    { name: "dark", BG: "#191714", CARD: "#24211E", LINE: "#696259", FG: "#E8E3D8", RED: "#F55E47", CODE: "#09090B" },
                    { name: "light", BG: "#F7F4ED", CARD: "#FCFBF8", LINE: "#241E19", FG: "#221C16", RED: "#D12F1A", CODE: "#09090B" }
                ]
                Raised {
                    id: swatch
                    required property var modelData
                    readonly property bool chosen: Settings.theme === modelData.name
                    property string userText: ""
                    property string dataText: ""
                    readonly property var pal: Theme.paletteOf(userText) || Theme.paletteOf(dataText) || modelData
                    width: root.tileWidth
                    height: 92
                    interactive: true
                    focusRing: chosen
                    fill: pal.BG
                    // Framed in the live theme's line: its own would vanish
                    // on the other theme's card.
                    edge: chosen ? Theme.cyan : Theme.line
                    shadow: edge
                    onClicked: Riso.run(["theme", modelData.name])

                    StateFile {
                        path: Paths.config + "/themes/" + swatch.modelData.name + ".theme"
                        onRead: text => swatch.userText = text
                    }
                    StateFile {
                        path: Paths.data + "/themes/" + swatch.modelData.name + ".theme"
                        onRead: text => swatch.dataText = text
                    }

                    // A tiny desktop: the bar, the red tile, a window.
                    Rectangle {
                        x: 2; y: 2
                        width: parent.width - 4
                        height: 18
                        color: swatch.pal.CARD
                        topLeftRadius: Theme.radius - 2
                        topRightRadius: Theme.radius - 2
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: swatch.pal.LINE }
                        Rectangle { x: 7; y: 4; width: 9; height: 9; radius: 2; color: swatch.pal.RED; rotation: -3 }
                        Rectangle { x: 21; y: 6; width: 34; height: 5; radius: 2; color: swatch.pal.FG }
                    }
                    Rectangle {
                        x: 18; y: 33
                        width: 72; height: 40
                        color: swatch.pal.CODE
                        border.width: 2
                        border.color: swatch.pal.LINE
                        Dots { x: 5; y: 5; size: 4; spacing: 2 }
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 10
                        text: swatch.modelData.name
                        color: swatch.pal.FG
                        font.family: Theme.display
                        font.pixelSize: 17
                        font.weight: Font.Bold
                        font.capitalization: Font.Capitalize
                    }
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: 8
                spacing: 8
                Meta { text: "theme" }
                Kbd { text: "T"; caption: "toggles" }
                Kbd { keys: ["SUPER", "SHIFT", "T"]; caption: "anywhere" }
            }
        }

        // ── Wallpapers ────────────────────────────────────────────────────
        Column {
            width: parent.width
            Meta { text: "wallpaper for the " + Settings.theme + " theme" }

            // A cell is a tile and a gutter, the tile `margin` in from its
            // top left: room for a lifted face before it and for the shadow
            // after it, inside the clip. The grid starts `margin` early, so
            // the faces line up with the pad, a gutter apart; the same room
            // spaces the tiles from the captions above and below.
            GridView {
                id: grid
                readonly property int margin: (Theme.gutter - Theme.elevSmall) / 2
                x: -margin
                width: root.columns * cellWidth
                // Four across (the arrow keys count on it), three rows shown;
                // more of your own scroll.
                height: Math.min(3, Math.ceil(count / root.columns)) * cellHeight
                cellWidth: root.tileWidth + Theme.gutter
                cellHeight: root.tileHeight + Theme.gutter
                clip: true
                interactive: count > 3 * root.columns
                boundsBehavior: Flickable.StopAtBounds
                model: Walls.list

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool chosen: modelData.name === Walls.name
                    readonly property bool selected: index === root.current
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Raised {
                        id: tile
                        x: grid.margin
                        y: grid.margin
                        width: root.tileWidth
                        height: root.tileHeight
                        interactive: true
                        elev: cell.chosen ? Theme.elevMedium : Theme.elevSmall
                        focusRing: cell.chosen || cell.selected
                        edge: cell.chosen ? Theme.cyan : (cell.selected ? Theme.yellow : Theme.line)
                        shadow: cell.chosen ? Theme.cyan : Theme.line
                        fill: Theme.muted
                        clipFace: true
                        onClicked: {
                            root.current = cell.index;
                            root.pick(cell.index);
                        }

                        Image {
                            anchors.fill: parent
                            anchors.margins: Theme.border
                            source: "file://" + cell.modelData.path
                            sourceSize: Qt.size(328, 184)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Rectangle {
                            visible: cell.chosen || tile.hovered || cell.selected
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.margins: 6
                            width: tag.implicitWidth + 12
                            height: 20
                            radius: Theme.radiusSmall
                            color: Theme.ink
                            Meta {
                                id: tag
                                anchors.centerIn: parent
                                text: cell.modelData.name
                                color: Theme.paper
                                size: 10
                                tracking: 0
                            }
                        }
                    }
                }
            }
            // In capitals but for the path, which would name a folder that
            // does not exist.
            Meta {
                text: "YOUR OWN: " + Paths.tilde(Paths.config + "/wallpapers") + "  ·  ARROWS AND ENTER PICK"
                caps: false
                size: 10
            }
        }

        // ── Details ───────────────────────────────────────────────────────
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    ["TITLEBARS", "Title bars", "panel-top"],
                    ["SHADOWS", "Shadows", "layers"],
                    ["DESK_CARD", "Desk card", "flag"],
                    ["MOTION", "Motion", "sparkles"],
                    ["DND", "Quiet", "bell-off"]
                ]
                Choice {
                    required property var modelData
                    text: modelData[1]
                    icon: modelData[2]
                    chosen: Settings.get(modelData[0]) === "on"
                    chosenFill: Theme.cyan
                    chosenInk: Theme.stampInk
                    onClicked: Riso.run(["set", modelData[0], "toggle"])
                }
            }
            Choice {
                // On: terminals follow the theme; off: they stay dark, like
                // the site's code panels. A label that does not change, so
                // the six share one row either way.
                text: "Terminal theme"
                icon: "terminal"
                chosen: Settings.termTheme === "match"
                chosenFill: Theme.cyan
                chosenInk: Theme.stampInk
                onClicked: Riso.run(["set", "TERM_THEME", Settings.termTheme === "match" ? "dark" : "match"])
            }
        }
    }
}
