pragma Singleton

import QtQuick
import Quickshell

// One clock for the whole shell. Minutes, except while something on screen
// counts seconds (a recording): then the shell wakes once a second.
Singleton {
    id: root

    property bool seconds: false
    readonly property date now: clock.date
    readonly property real epoch: Math.floor(clock.date.getTime() / 1000)

    readonly property string hhmm: Qt.formatTime(now, "HH:mm")
    readonly property string day: Qt.formatDate(now, "ddd d MMM").toUpperCase()
    readonly property string longDate: Qt.formatDate(now, "dddd d MMMM yyyy")

    SystemClock {
        id: clock
        precision: root.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }
}
