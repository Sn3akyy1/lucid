import QtQuick
import Quickshell.Wayland

// Own the native capture only while the UI actually requests a preview.
// Inactive overlays must not retain a ScreencopyView or its source callbacks.
Item {
    id: root

    property var toplevel: null
    property bool capturing: false
    property bool live: false
    property size constraintSize: Qt.size(0, 0)
    readonly property var source: PreviewSources.source(root.toplevel, root.capturing)
    readonly property bool hasContent: capture.item !== null && capture.item.hasContent

    implicitWidth: capture.implicitWidth
    implicitHeight: capture.implicitHeight

    Loader {
        id: capture
        anchors.fill: parent
        active: root.source !== null
        sourceComponent: ScreencopyView {
            captureSource: root.source
            live: root.capturing && root.live
            constraintSize: root.constraintSize
        }
    }
}
