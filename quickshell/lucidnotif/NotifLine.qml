import QtQuick
import Quickshell.Services.Notifications
import qs

// an older notification under a collapsed stack's head: one line, who and
// what, joined on to the stack. clicking it opens the stack
Item {
    id: line

    property var notification: null
    property int topRadius: Theme.shapeXs
    property int bottomRadius: Theme.shapeXs
    property string groupKey: ""
    property bool fresh: false
    property bool interactive: true
    property bool redacted: false
    // lines up with the head card's text, past its avatar
    property int textLeft: Theme.dp(52)
    readonly property NotifTones tones: NotifTones {
        fresh: line.fresh
        critical: !!line.notification && line.notification.urgency === NotificationUrgency.Critical
    }
    readonly property string summary: line.notification && line.notification.summary !== undefined ? line.notification.summary : ""
    readonly property string body: line.notification && line.notification.body !== undefined ? line.notification.body.replace(/<[^>]*>/g, "").replace(/\s+/g, " ") : ""

    implicitHeight: Theme.dp(36)
    height: line.implicitHeight

    Rectangle {
        anchors.fill: parent
        topLeftRadius: line.topRadius
        topRightRadius: line.topRadius
        bottomLeftRadius: line.bottomRadius
        bottomRightRadius: line.bottomRadius
        color: Theme.layer(line.tones.surface, line.tones.ink, line.interactive && area.containsMouse ? Theme.stateHover * 0.6 : 0)

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.ms(180)
            }

        }

    }

    Row {
        id: words

        anchors.left: parent.left
        anchors.leftMargin: Theme.dp(14) + line.textLeft
        anchors.right: age.left
        anchors.rightMargin: Theme.dp(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.dp(6)
        clip: true

        Text {
            id: who

            width: Math.min(implicitWidth, words.width * (bodyText.visible ? 0.5 : 1))
            text: line.redacted ? I18n.tr("New notification") : line.summary
            color: line.tones.ink
            font.family: Theme.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: Theme.fs(12)
            font.variableAxes: Theme.axes(Theme.fs(12), 600, 0)
            elide: Text.ElideRight
        }

        Text {
            id: bodyText

            width: Math.max(0, words.width - who.width - words.spacing)
            visible: !line.redacted && line.body !== "" && Prefs.toastShowBody
            text: line.body
            color: line.tones.subInk
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fs(12)
            font.variableAxes: Theme.axes(Theme.fs(12), 420, 0)
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

    }

    Text {
        id: age

        anchors.right: parent.right
        anchors.rightMargin: Theme.dp(16)
        anchors.verticalCenter: parent.verticalCenter
        text: (Prefs.notifTimestamps && line.notification) ? Notifs.relLabel(line.notification.id) : ""
        color: line.tones.dimInk
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fs(11)
        font.variableAxes: Theme.axes(Theme.fs(11), 450, 0)
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        enabled: line.interactive
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifs.toggleGroup(line.groupKey)
    }

}
