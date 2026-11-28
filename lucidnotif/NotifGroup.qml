import QtQuick
import qs

// one app's notifications as a connected stack: segments joined by thin
// seams, round on the stack's two ends and tight where they meet.
// collapsed it is the newest card with the next ones as single lines under
// it; expanded it is a heading and every card in full
Item {
    id: group

    property var row: null
    property bool interactive: true
    property bool redacted: false
    // the shade puts what just came in on the accent container
    property bool freshTint: false

    readonly property var items: group.row ? group.row.items : []
    readonly property int count: group.row ? group.row.count : 0
    readonly property string groupKey: group.row ? group.row.key : ""
    readonly property string appName: group.row ? group.row.appName : ""
    readonly property bool expanded: group.row ? group.row.expanded === true : false
    readonly property bool stacked: group.count > 1 && !group.expanded
    readonly property bool fresh: group.freshTint && group.row && group.row.section === 0
    // the stack's ends, and the joins between its segments
    readonly property int outerRadius: Theme.radiusLg
    readonly property int innerRadius: Theme.shapeXs
    readonly property int seam: Theme.dp(3)
    readonly property int previewMax: 2
    readonly property var previews: group.stacked ? group.items.slice(1, 1 + group.previewMax) : []
    readonly property int textLeft: Prefs.notifShowIcons ? Theme.dp(52) : 0

    implicitHeight: content.implicitHeight

    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.ms(300)
            easing.type: Easing.Bezier
            easing.bezierCurve: Theme.easeEmphasizedDecel
        }

    }

    NotifTones {
        id: headTones

        fresh: group.fresh
    }

    Column {
        id: content

        width: parent.width
        spacing: group.seam

        // expanded: the app's own heading, carrying the stack's controls
        Rectangle {
            id: heading

            width: parent.width
            height: Theme.dp(52)
            visible: group.expanded
            topLeftRadius: group.outerRadius
            topRightRadius: group.outerRadius
            bottomLeftRadius: group.innerRadius
            bottomRightRadius: group.innerRadius
            color: Theme.layer(headTones.surface, headTones.ink, group.interactive && headArea.containsMouse ? Theme.stateHover * 0.6 : 0)

            MouseArea {
                id: headArea

                anchors.fill: parent
                hoverEnabled: true
                enabled: group.interactive
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifs.toggleGroup(group.groupKey)
            }

            NotifAvatar {
                id: groupAvatar

                anchors.left: parent.left
                anchors.leftMargin: Theme.dp(14)
                anchors.verticalCenter: parent.verticalCenter
                visible: Prefs.notifShowIcons
                size: Theme.dp(32)
                framed: true
                iconOnly: true
                tones: headTones
                notification: group.items.length > 0 ? group.items[0] : null
            }

            Column {
                anchors.left: parent.left
                anchors.leftMargin: Theme.dp(14) + (Prefs.notifShowIcons ? Theme.dp(44) : 0)
                anchors.right: headControls.left
                anchors.rightMargin: Theme.dp(8)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    width: parent.width
                    text: group.appName
                    color: headTones.ink
                    font.family: Theme.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: Theme.fs(13)
                    font.variableAxes: Theme.axes(Theme.fs(13), 600, 0)
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: I18n.tr("%1 notifications", group.count)
                    color: headTones.dimInk
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fs(11)
                    font.variableAxes: Theme.axes(Theme.fs(11), 450, 0)
                    elide: Text.ElideRight
                }

            }

            Row {
                id: headControls

                anchors.right: parent.right
                anchors.rightMargin: Theme.dp(14)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(6)

                NotifGhostButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: group.interactive
                    size: Theme.dp(30)
                    iconSize: Theme.dp(17)
                    iconPath: Notifs.icons.delete_sweep
                    tint: headTones.subInk
                    onClicked: Notifs.clearGroup(group.groupKey)
                }

                NotifCountPill {
                    anchors.verticalCenter: parent.verticalCenter
                    count: group.count
                    open: true
                    tones: headTones
                    onClicked: Notifs.toggleGroup(group.groupKey)
                }

            }

        }

        Repeater {
            id: cardRepeater

            model: group.expanded ? group.items : group.items.slice(0, 1)

            NotifSurface {
                required property var modelData
                required property int index
                readonly property bool first: index === 0 && !group.expanded
                readonly property bool last: group.expanded ? index === group.items.length - 1 : group.previews.length === 0

                width: content.width
                notification: modelData
                topRadius: first ? group.outerRadius : group.innerRadius
                bottomRadius: last ? group.outerRadius : group.innerRadius
                // only the collapsed head carries the group's controls
                groupCount: (group.stacked && index === 0) ? group.count : 0
                groupKey: group.groupKey
                inGroup: group.expanded
                fresh: group.fresh
                interactive: group.interactive
                redacted: group.redacted
            }

        }

        // collapsed: the next ones, a line each
        Repeater {
            model: group.previews

            NotifLine {
                required property var modelData
                required property int index

                width: content.width
                notification: modelData
                topRadius: group.innerRadius
                bottomRadius: index === group.previews.length - 1 ? group.outerRadius : group.innerRadius
                groupKey: group.groupKey
                fresh: group.fresh
                interactive: group.interactive
                redacted: group.redacted
                textLeft: group.textLeft
            }

        }

    }

}
