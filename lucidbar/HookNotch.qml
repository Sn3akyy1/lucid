import QtQuick
import qs
import qs.lucidui

// A neutral host for application-owned text/icon/progress, created on demand.
BarPill {
    id: root
    required property var entry
    readonly property string notchKey: root.entry.key
    compactInteractive: false
    opensOnHover: false
    shown: true
    compactWidth: root.entry.width > 0 ? Theme.dp(root.entry.width) : Math.max(Theme.dp(32), Math.min(Theme.dp(600), Math.ceil(measure.advanceWidth) + Theme.dp(root.entry.icon ? 48 : 24)))

    TextMetrics {
        id: measure
        text: root.entry.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontLabelLg
    }

    compactContent: Item {
        anchors.fill: parent
        opacity: root.entry.enabled ? 1 : 0.45
        Row {
            id: face
            anchors.centerIn: parent
            spacing: Theme.dp(6)
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.entry.icon !== ""
                name: root.entry.icon
                size: Math.min(Theme.dp(18), root.compactHeight - Theme.dp(8))
                color: Theme.text
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.entry.text
                textFormat: Text.PlainText
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLabelLg
                elide: Text.ElideRight
                width: Math.min(implicitWidth, Math.max(0, root.compactWidth - Theme.dp(root.entry.icon ? 48 : 24)))
            }
        }
        Rectangle {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Theme.dp(8)
            anchors.bottomMargin: Theme.dp(3)
            visible: root.entry.progress >= 0
            width: Math.max(0, parent.width - Theme.dp(16)) * Math.max(0, root.entry.progress)
            height: Theme.dp(2)
            radius: height / 2
            color: Theme.accent
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.entry.enabled
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => NotchHook.clicked(root.notchKey, mouse.button === Qt.RightButton ? "right" : (mouse.button === Qt.MiddleButton ? "middle" : "left"))
        }
    }
}
