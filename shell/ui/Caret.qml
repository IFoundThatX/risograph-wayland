import QtQuick
import qs.services

// The site's terminal caret: a red block that blinks hard, on and off with
// no fade. It holds still and lit while not `blinking`, or with motion off.
Rectangle {
    id: root

    property bool blinking: true

    color: Theme.red

    SequentialAnimation on opacity {
        running: root.blinking && Theme.motion
        loops: Animation.Infinite
        // A stopped animation keeps the value it set last, which may be off.
        onRunningChanged: if (!running) root.opacity = 1
        PropertyAction { value: 1 }
        PauseAnimation { duration: 550 }
        PropertyAction { value: 0 }
        PauseAnimation { duration: 550 }
    }
}
