import QtQuick
import qs
import qs.lucidui

// m3 expressive common button: full-shape at rest, corners morph in under press
Item {
    id: btn

    property string text: ""
    property string variant: "tonal" // "filled" | "tonal" | "outlined" | "text"
    property bool enabled: true
    property bool destructive: false
    // a material symbol name
    property string iconPath: ""
    readonly property color baseColor: {
        if (btn.variant === "filled")
            return btn.destructive ? Theme.error : Theme.accent;

        if (btn.variant === "tonal")
            return btn.destructive ? Theme.errorContainer : Theme.secondaryContainer;

        return "transparent";
    }
    readonly property color labelColor: {
        if (btn.variant === "filled")
            return btn.destructive ? Theme.fgError : Theme.fgAccent;

        if (btn.variant === "tonal")
            return btn.destructive ? Theme.fgErrorContainer : Theme.fgSecondaryContainer;

        return btn.destructive ? Theme.error : Theme.text;
    }

    signal clicked()

    implicitHeight: Theme.dp(40)
    implicitWidth: content.implicitWidth + (btn.variant === "text" ? Theme.dp(26) : Theme.dp(46))
    opacity: btn.enabled ? 1 : 0.38
    readonly property bool jellyWobbling: squish.wobbling
    transform: Jelly {
        id: squish

        target: btn
        frequency: 6
    }

    Rectangle {
        anchors.fill: parent
        radius: area.pressed ? Theme.shapeMd : Theme.pill(height)
        color: btn.baseColor
        border.width: btn.variant === "outlined" ? 1 : 0
        border.color: Theme.outlineStrong

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: btn.labelColor
            opacity: !btn.enabled ? 0 : (area.pressed ? Theme.statePressed : (area.containsMouse ? Theme.stateHover : 0))

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durQuick
                }

            }

        }

        Behavior on radius {
            NumberAnimation {
                duration: Theme.durFastSpatial
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.curveDefaultSpatial
            }

        }

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.durShort
            }

        }

    }

    Row {
        id: content

        anchors.centerIn: parent
        spacing: Theme.dp(8)

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: btn.iconPath !== ""
            name: btn.iconPath
            size: Theme.dp(19)
            color: btn.labelColor
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: btn.text
            color: btn.labelColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLabelLg
            font.variableAxes: Theme.axes(Theme.fontLabelLg, 520, 0)
            font.weight: Font.Medium
            font.letterSpacing: 0.1

            Behavior on color {
                enabled: !Theme.paletteSwap

                ColorAnimation {
                    duration: Theme.durShort
                }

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
        onPressedChanged: squish.kick(area.pressed ? -0.1 : 0.08)
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durShort
        }

    }

}
