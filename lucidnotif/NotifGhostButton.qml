import QtQuick
import qs

// m3 icon button: standard (no container until touched) or, given a
// container colour, tonal. `active` is the toggle's solid accent fill
Item {
    id: btn

    property string iconPath: ""
    property int size: Theme.dp(26)
    property int iconSize: Theme.dp(17)
    property bool active: false
    property color tint: Theme.subtext
    property color activeTint: Theme.accent
    property color activeInk: Theme.fgAccent
    // transparent: a standard icon button
    property color container: "transparent"
    property bool enabled: true
    readonly property bool hovered: area.containsMouse
    readonly property bool tonal: btn.container.a > 0
    readonly property color face: btn.active ? btn.activeTint : btn.container
    readonly property color ink: btn.active ? btn.activeInk : (btn.tonal ? btn.tint : (area.containsMouse ? Theme.text : btn.tint))

    signal clicked()

    implicitWidth: btn.size
    implicitHeight: btn.size
    opacity: btn.enabled ? 1 : 0.38

    // the container, solid; the state layer rides on it
    Rectangle {
        anchors.fill: parent
        radius: area.pressed ? Theme.shapeMd : width / 2
        color: btn.face
        visible: btn.active || btn.tonal

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.ms(180)
            }

        }

        Behavior on radius {
            NumberAnimation {
                duration: Theme.ms(220)
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

    }

    Rectangle {
        anchors.fill: parent
        radius: area.pressed ? Theme.shapeMd : width / 2
        color: btn.ink
        opacity: !btn.enabled ? 0 : (area.pressed ? Theme.statePressed : (area.containsMouse ? Theme.stateHover : 0))

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.ms(120)
            }

        }

        Behavior on radius {
            NumberAnimation {
                duration: Theme.ms(220)
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

    }

    NotifIcon {
        anchors.centerIn: parent
        size: btn.iconSize
        path: btn.iconPath
        color: btn.ink
        fill: btn.active ? 1 : 0

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.ms(140)
            }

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
