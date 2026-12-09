import QtQuick
import qs.services
import qs.ink

// The focused window, typed in whenever it changes, with its class as a small
// tag in front. With nothing focused: "— empty panel —", as a comic's blank
// frame.
Item {
    id: root

    readonly property bool empty: Wm.title === ""
    readonly property string cls: Wm.appClass.toUpperCase().substring(0, 18)

    clip: true

    Row {
        id: line
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, (root.width - width) / 2)
        spacing: 8

        Rectangle {
            id: tag
            visible: !root.empty && root.cls !== "" && root.width > 260
            anchors.verticalCenter: parent.verticalCenter
            width: tagText.implicitWidth + 10
            height: 16
            radius: 3
            color: "transparent"
            border.width: 1.5
            border.color: Theme.fgDim

            Text {
                id: tagText
                anchors.centerIn: parent
                text: root.cls
                color: Theme.fgDim
                font.family: Theme.mono
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 0.8
            }
        }

        Typewriter {
            id: title
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, root.width - (tag.visible ? tag.width + line.spacing : 0))
            text: root.empty ? "— empty panel —" : Wm.title
            color: root.empty ? Theme.fgDim : Theme.fg
            family: Theme.mono
            pixelSize: 11
            weight: Font.Normal
        }
    }
}
