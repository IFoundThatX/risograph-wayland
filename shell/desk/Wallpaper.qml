import QtQuick
import qs.services

// The picture, decoded at the screen's size (a 2560px JPEG costs a fraction
// of the memory that way). A new one fades in over the old one when motion
// is on; the old one is then dropped from the scene.
Item {
    id: root

    property string source: ""
    property bool frontA: true
    property bool fading: false

    onSourceChanged: {
        const back = frontA ? b : a;
        const url = source ? "file://" + source : "";
        if (back.source.toString() === url && back.status === Image.Ready) settle(back);
        else back.source = url;
    }

    function settle(img: Image): void {
        if (img.status !== Image.Ready) return;
        if ((img === a) === frontA && img.visible) return;
        img.opacity = 0;
        frontA = img === a;
        fading = true;
        fade.target = img;
        fade.restart();
    }

    NumberAnimation {
        id: fade
        property: "opacity"
        from: 0
        to: 1
        duration: Theme.motion ? 350 : 0
        easing.type: Easing.OutCubic
        onFinished: root.fading = false
    }

    Image {
        id: a
        anchors.fill: parent
        visible: root.frontA || root.fading
        z: root.frontA ? 1 : 0
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.width, root.height)
        asynchronous: true
        cache: false
        onStatusChanged: root.settle(a)
    }
    Image {
        id: b
        anchors.fill: parent
        visible: !root.frontA || root.fading
        z: root.frontA ? 0 : 1
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(root.width, root.height)
        asynchronous: true
        cache: false
        onStatusChanged: root.settle(b)
    }
}
