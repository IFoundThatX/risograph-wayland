import QtQuick
import Quickshell
import qs.services

// The balloons: one window per notice on screen. Variants keeps each
// notice's window across changes to the list, so a balloon is only made
// when its notice arrives and only goes once its exit has played.
Scope {
    Variants {
        model: Notices.shown
        BalloonWindow {}
    }
}
