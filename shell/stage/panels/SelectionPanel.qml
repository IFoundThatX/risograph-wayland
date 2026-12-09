import QtQuick
import Quickshell
import qs.services
import qs.stage

// What X holds right now: CLIPBOARD (Ctrl+C) and PRIMARY (the mouse
// selection). Enter on PRIMARY copies it into CLIPBOARD; Enter on CLIPBOARD
// sets it again as plain text, which drops formatting a page put on it.
ListPanel {
    id: panel
    title: "SELECTIONS"
    icon: "copy"
    panelWidth: 640
    placeholder: "clipboard and primary"
    hints: [["↑↓", "PICK"], ["⏎", "COPY"], ["ESC", "CLOSE"]]

    property string clipText: ""
    property string primaryText: ""

    function flat(t) { return t.replace(/\s+/g, " ").trim() }

    items: [
        { key: "clipboard", title: flat(clipText) || "<empty>", subtitle: "CLIPBOARD · set again as plain text", icon: "clipboard", mono: true, disabled: !clipText },
        { key: "primary", title: flat(primaryText) || "<empty>", subtitle: "PRIMARY · copy into the clipboard", icon: "square-dashed-mouse-pointer", mono: true, disabled: !primaryText },
        { key: "clear", title: "Clear both", subtitle: "empty CLIPBOARD and PRIMARY", icon: "trash-2", iconTone: "alert" }
    ]

    Component.onCompleted: Clip.readSelections()

    Connections {
        target: Clip
        function onSelectionsRead(c, p) {
            panel.clipText = c
            panel.primaryText = p
        }
    }

    onActivated: row => {
        if (row.key === "clipboard") Clip.copy(clipText)
        else if (row.key === "primary") Clip.copy(primaryText)
        else Riso.run(["sh", "-c", "printf '' | xclip -selection clipboard; printf '' | xclip -selection primary"])
        Riso.osd("copy", 1, false, row.key === "clear" ? "SELECTIONS CLEARED" : row.title.substring(0, 40))
        Riso.close()
    }
}
