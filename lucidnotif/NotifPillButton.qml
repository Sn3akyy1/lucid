import QtQuick
import qs

// m3 filled / tonal button: a solid pill with an optional leading icon.
// the corners pull in while it is held
Item {
    id: btn

    property string label: ""
    property string iconPath: ""
    property color container: Theme.accentContainer
    property color ink: Theme.fgAccentContainer
    property int pillHeight: Theme.dp(36)
    property int fontSize: Theme.fs(12)
    property bool enabled: true
    readonly property bool hovered: area.containsMouse

    signal clicked()

    implicitWidth: row.implicitWidth + (btn.iconPath !== "" ? Theme.dp(30) : Theme.dp(36))
    implicitHeight: btn.pillHeight
    opacity: btn.enabled ? 1 : 0.38

    Rectangle {
        id: face

        anchors.fill: parent
        radius: area.pressed ? Theme.shapeMd : height / 2
        color: Theme.layer(btn.container, btn.ink, !btn.enabled ? 0 : (area.pressed ? Theme.statePressed : (area.containsMouse ? Theme.stateHover : 0)))

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.ms(140)
            }

        }

        Behavior on radius {
            NumberAnimation {
                duration: Theme.ms(240)
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Theme.dp(6)

        NotifIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: btn.iconPath !== ""
            size: Math.round(btn.fontSize * 1.4)
            path: btn.iconPath
            color: btn.ink
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: btn.label
            color: btn.ink
            font.family: Theme.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: btn.fontSize
            font.variableAxes: Theme.axes(btn.fontSize, 600, 0)
        }

    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.ms(150)
        }

    }

}
