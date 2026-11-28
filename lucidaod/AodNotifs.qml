import QtQuick
import qs
import "../lucidnotif"

// what came in, as the apps that sent it, newest first and a few at most
Row {
    id: shelf

    property var tokens: null
    // groups only: one face per app, as the lock's shelf draws them
    readonly property var groups: (Notifs.rows || []).filter((r) => {
        return r && r.kind === "group";
    })
    readonly property int most: 5
    readonly property int extra: Math.max(0, shelf.groups.length - shelf.most)
    readonly property real face: Theme.dp(24)
    readonly property bool any: shelf.groups.length > 0

    spacing: Theme.dp(10)

    Repeater {
        model: shelf.any ? shelf.groups.slice(0, shelf.most) : []

        NotifAvatar {
            required property var modelData

            anchors.verticalCenter: parent.verticalCenter
            size: shelf.face
            notification: modelData.items && modelData.items.length > 0 ? modelData.items[0] : null
            iconOnly: true
            opacity: 0.8
        }

    }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: shelf.extra > 0
        text: "+" + shelf.extra
        color: shelf.tokens.subtext
        font.family: shelf.tokens.fontFamily
        font.pixelSize: shelf.tokens.fontBodyMd
        font.variableAxes: shelf.tokens.axes(shelf.tokens.fontBodyMd, 520, 0)
    }

}
