import QtQuick
import qs
import qs.lucidui

// an m3 expressive button group, lucidui's ButtonGroup with room for a
// tooltip: members 2dp apart and round, the picked one fills with primary and
// squares off as a switched-on ShotButton does
Row {
    id: grp

    // [{ key, icon, label, tip }]
    property var options: []
    property string current: ""
    property bool tipAbove: true
    property bool disabled: false
    readonly property int h: Theme.dp(40)
    // the picked member's corners
    readonly property real square: Theme.rad(12)

    signal picked(string key)

    spacing: Theme.dp(2)
    opacity: grp.disabled ? 0.45 : 1

    Repeater {
        id: rep

        model: grp.options

        Item {
            id: seg

            required property var modelData
            readonly property bool on: grp.current === seg.modelData.key
            readonly property real press: area.pressed ? grp.square * 0.3 : 0

            width: seg.modelData.label ? Math.max(Theme.dp(52), lbl.implicitWidth + Theme.dp(28)) : Theme.dp(52)
            height: grp.h

            Rectangle {
                id: box

                anchors.fill: parent
                color: seg.on ? Theme.primary : Theme.surfaceHighest
                radius: (seg.on ? grp.square : grp.h / 2) - seg.press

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
                        duration: Theme.durDefaultEffects
                    }

                }

            }

            StateLayer {
                id: area

                radius: box.radius
                tint: seg.on ? Theme.fgPrimary : Theme.text
                disabled: grp.disabled
                onClicked: grp.picked(seg.modelData.key)
            }

            Icon {
                visible: !!seg.modelData.icon
                anchors.centerIn: parent
                name: seg.modelData.icon || ""
                size: Theme.dp(22)
                fill: seg.on ? 1 : 0
                color: seg.on ? Theme.fgPrimary : Theme.subtext
            }

            LText {
                id: lbl

                anchors.centerIn: parent
                visible: !seg.modelData.icon
                text: seg.modelData.label || ""
                role: "labelLarge"
                color: seg.on ? Theme.fgPrimary : Theme.subtext
            }

            ShotTip {
                text: seg.modelData.tip || ""
                hovered: area.containsMouse && !area.pressed
                above: grp.tipAbove
            }

        }

    }

}
