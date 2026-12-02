import QtQuick
import qs

// one segment of a stack in the shade: its own surface, swipes sideways to
// dismiss. the corners say where it sits: round on the stack's ends, tight
// where it joins its neighbour
Item {
    id: item

    property var notification: null
    property int topRadius: Theme.radiusLg
    property int bottomRadius: Theme.radiusLg
    property int groupCount: 0
    property string groupKey: ""
    property bool inGroup: false
    property bool fresh: false
    // false on the lock screen, where a card must not be able to start anything
    property bool interactive: true
    property bool redacted: false

    property real arrivalGlow: 0
    readonly property real throwLimit: Math.max(Theme.dp(56), item.width * 0.3)
    readonly property bool grouped: item.groupCount > 1
    readonly property NotifTones tones: body.tones

    implicitHeight: surface.height
    height: surface.height
    Component.onCompleted: {
        if (item.notification && Notifs.markShown(item.notification.id))
            glowAnim.start();

    }

    Rectangle {
        id: surface

        readonly property color ground: item.arrivalGlow > 0 ? Theme._mix(item.tones.surface, item.tones.progress, item.arrivalGlow * 0.28) : item.tones.surface

        width: item.width
        height: body.implicitHeight + (item.inGroup ? Theme.dp(24) : Theme.dp(28))
        topLeftRadius: item.topRadius
        topRightRadius: item.topRadius
        bottomLeftRadius: item.bottomRadius
        bottomRightRadius: item.bottomRadius
        color: Theme.layer(surface.ground, item.tones.ink, item.interactive && body.hovered && !dragArea.drag.active ? Theme.stateHover * 0.6 : 0)
        opacity: 1 - Math.min(0.85, Math.abs(x) / (item.width * 0.8))
        clip: true

        NotifCard {
            id: body

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Theme.dp(14)
            anchors.rightMargin: Theme.dp(14)
            anchors.topMargin: item.inGroup ? Theme.dp(12) : Theme.dp(14)
            notification: item.notification
            interactive: item.interactive
            redacted: item.redacted
            fresh: item.fresh
            bodyLines: 6
            showAppName: !item.inGroup
            showAvatar: !item.inGroup
            // under the heading's text, past its smaller avatar
            indent: item.inGroup
            indentWidth: Theme.dp(44)

            // the collapsed head of a stack: how deep it goes, and the way in
            trailingContent: [
                NotifCountPill {
                    visible: item.grouped
                    count: item.groupCount
                    tones: body.tones
                    onClicked: Notifs.toggleGroup(item.groupKey)
                }
            ]
        }

        MouseArea {
            id: dragArea

            property bool moved: false

            anchors.fill: parent
            z: -1
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            drag.target: surface
            drag.axis: Drag.XAxis
            drag.minimumX: -item.width
            drag.maximumX: item.width
            onPressed: dragArea.moved = false
            onPositionChanged: {
                if (Math.abs(surface.x) > 4)
                    dragArea.moved = true;

            }
            onReleased: {
                if (Math.abs(surface.x) > item.throwLimit)
                    throwOut.start();
                else
                    snapBack.start();
            }
            onClicked: {
                if (dragArea.moved)
                    return ;

                if (item.grouped) {
                    Notifs.toggleGroup(item.groupKey);
                    return ;
                }
                // a lone card behaves like its popup did: open what sent it
                const n = item.notification;
                if (!n || !n.actions)
                    return ;

                for (var i = 0; i < n.actions.length; i++) {
                    if (n.actions[i].identifier === "default") {
                        Notifs.invokeAction(n.actions[i]);
                        return ;
                    }
                }
            }

            HeldPointer {
                held: dragArea.drag.active
                cursor: Qt.PointingHandCursor
            }

        }

        NumberAnimation {
            id: snapBack

            target: surface
            property: "x"
            to: 0
            duration: Theme.ms(260)
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeEmphasizedDecel
        }

        NumberAnimation {
            id: throwOut

            target: surface
            property: "x"
            to: surface.x > 0 ? item.width * 1.15 : -item.width * 1.15
            duration: Theme.ms(190)
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeEmphasizedAccel
            onFinished: Notifs.dismiss(item.notification)
        }

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.ms(180)
            }

        }

        Behavior on height {
            NumberAnimation {
                duration: Theme.ms(260)
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

        }

    }

    NumberAnimation {
        id: glowAnim

        target: item
        property: "arrivalGlow"
        from: 1
        to: 0
        duration: Theme.ms(900)
        easing.type: Easing.InCubic
    }

}
