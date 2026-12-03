import QtQuick
import qs

// one waiting notification. on the bar it swipes up, back towards the bar it came
// from, because it lives inside the module's own clipping surface; in the corner it
// swipes right, off the screen's edge
Item {
    id: popupCard

    property var notification: null
    property color surfaceColor: "transparent"
    property color borderColor: "transparent"
    property int radius: Theme.radiusLg
    property int sidePadding: Theme.dp(14)
    // "up" or "right": the way a swipe throws it out
    property string throwSide: "up"
    readonly property bool throwsRight: popupCard.throwSide === "right"
    // driven by the pill's swap animation; anchors own y, so this is a transform
    property real swapOffset: 0

    readonly property int notifId: popupCard.notification && popupCard.notification.id !== undefined ? popupCard.notification.id : -1

    function defaultAction() {
        const n = popupCard.notification;
        if (!n || !n.actions)
            return null;

        for (var i = 0; i < n.actions.length; i++) {
            if (n.actions[i].identifier === "default")
                return n.actions[i];

        }
        return null;
    }

    function activate() {
        const a = popupCard.defaultAction();
        if (a)
            Notifs.invokeAction(a);
        else
            Notifs.shadeRequested();
        Notifs.popupDrop(popupCard.notifId);
    }

    // a replacement at the top should start from rest, not from a stale drag
    onNotificationChanged: {
        sled.x = 0;
        sled.y = 0;
    }
    implicitHeight: body.implicitHeight + Theme.dp(28)
    height: popupCard.implicitHeight
    transform: Translate {
        y: popupCard.swapOffset
    }

    Rectangle {
        anchors.fill: parent
        radius: popupCard.radius
        color: popupCard.surfaceColor
        border.width: popupCard.borderColor.a > 0 ? 1 : 0
        border.color: popupCard.borderColor
        clip: true

        Item {
            id: sled

            width: parent.width
            height: parent.height
            opacity: Math.max(0, 1 - (popupCard.throwsRight ? sled.x : -sled.y) / 110)

            NotifCard {
                id: body

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: popupCard.sidePadding
                anchors.rightMargin: popupCard.sidePadding
                anchors.topMargin: Theme.dp(14)
                notification: popupCard.notification
                bodyLines: Prefs.toastBodyLines
                // the popup is the pill's own surface: the marks turn, the ground does not
                tonalSurface: false
                baseColor: popupCard.surfaceColor.a > 0 ? Theme.alpha(popupCard.surfaceColor, 1) : Theme.bgOpaque
                onReplyToggled: (open) => {
                    Notifs.replyingId = open ? popupCard.notifId : -1;
                }
            }

            MouseArea {
                id: dragArea

                property bool moved: false

                anchors.fill: parent
                // the chips and the reply field sit above this and take their own clicks
                z: -1
                cursorShape: Qt.PointingHandCursor
                drag.target: sled
                drag.axis: popupCard.throwsRight ? Drag.XAxis : Drag.YAxis
                drag.minimumY: -(sled.height + 40)
                drag.maximumY: 0
                drag.minimumX: 0
                drag.maximumX: sled.width + 40
                onPressed: dragArea.moved = false
                onPositionChanged: {
                    if (Math.abs(sled.x) > 4 || Math.abs(sled.y) > 4)
                        dragArea.moved = true;

                }
                onReleased: {
                    if ((popupCard.throwsRight ? sled.x : -sled.y) > 34)
                        throwOut.start();
                    else
                        snapBack.start();
                }
                onClicked: {
                    if (!dragArea.moved)
                        popupCard.activate();

                }

                HeldPointer {
                    held: dragArea.drag.active
                    cursor: Qt.PointingHandCursor
                }

            }

            // let go short of a throw, it springs back and wobbles
            NumberAnimation {
                id: snapBack

                target: sled
                property: popupCard.throwsRight ? "x" : "y"
                to: 0
                duration: Theme.jelly > 0 ? Theme.ms(560) : Theme.ms(240)
                easing.type: Theme.jelly > 0 ? Easing.OutElastic : Easing.Bezier
                easing.amplitude: 1
                easing.period: 0.42
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

            NumberAnimation {
                id: throwOut

                target: sled
                property: popupCard.throwsRight ? "x" : "y"
                to: popupCard.throwsRight ? sled.width + 40 : -(sled.height + 40)
                duration: Theme.ms(190)
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedAccel
                onFinished: Notifs.dismiss(popupCard.notification)
            }

        }

    }

}
