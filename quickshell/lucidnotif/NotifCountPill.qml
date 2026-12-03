import QtQuick
import qs

// how many a stack holds, and the chevron that opens it. the chevron turns
// over once the stack is open
Item {
    id: pill

    property int count: 0
    property bool open: false
    property NotifTones tones: null
    readonly property color face: pill.tones ? pill.tones.fill : Theme.bgActive
    readonly property color ink: pill.tones ? pill.tones.fillInk : Theme.accent

    signal clicked()

    implicitWidth: row.implicitWidth + Theme.dp(16)
    implicitHeight: Theme.dp(26)

    Rectangle {
        anchors.fill: parent
        radius: area.pressed ? Theme.shapeSm : height / 2
        color: Theme.layer(pill.face, pill.ink, area.pressed ? Theme.statePressed : (area.containsMouse ? Theme.stateHover : 0))

        Behavior on radius {
            NumberAnimation {
                duration: Theme.ms(220)
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

    }

    Row {
        id: row

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: Theme.dp(1)
        spacing: Theme.dp(1)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: pill.count
            color: pill.ink
            font.family: Theme.fontFamily
            font.weight: Font.Bold
            font.pixelSize: Theme.fs(11)
            font.variableAxes: Theme.axes(Theme.fs(11), 680, 0)
        }

        NotifIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: Theme.dp(16)
            path: Notifs.icons.expand_more
            color: pill.ink
            rotation: pill.open ? 180 : 0

            Behavior on rotation {
                NumberAnimation {
                    duration: Theme.ms(300)
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Theme.easeEmphasizedDecel
                }

            }

        }

    }

    MouseArea {
        id: area

        anchors.fill: parent
        anchors.margins: -Theme.dp(4)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: pill.clicked()
    }

}
