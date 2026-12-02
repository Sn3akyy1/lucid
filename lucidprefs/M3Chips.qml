import QtQuick
import qs

// m3 filter chips, wrapping. options are { key, label, note } and the track
// colours match M3Segmented so a page can mix the two
Flow {
    id: chips

    property var options: []
    property var current: ""
    // membership rather than choice: every key in selectedKeys reads as picked
    property bool multi: false
    property var selectedKeys: []
    property bool enabled: true
    // a lone chip is worth showing as the current value even when there is
    // nothing else to pick, so this gates the click without dimming it
    property bool interactive: true

    signal chosen(var key)

    spacing: Theme.dp(8)

    Repeater {
        model: chips.options

        Rectangle {
            id: chip

            required property var modelData
            readonly property bool selected: chips.multi ? chips.selectedKeys.indexOf(chip.modelData.key) >= 0 : chips.current === chip.modelData.key

            width: label.implicitWidth + Theme.dp(30)
            height: Theme.dp(36)
            radius: Theme.pill(height)
            color: chip.selected ? Theme.accentContainer : Theme.bgSunken
            opacity: chips.enabled ? 1 : 0.38

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Theme.text
                opacity: !chips.enabled ? 0 : (area.pressed ? Theme.statePressed : (area.containsMouse ? Theme.stateHover : 0))

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.durQuick
                    }

                }

            }

            Text {
                id: label

                anchors.centerIn: parent
                text: chip.modelData.label
                color: chip.selected ? Theme.fgAccentContainer : Theme.subtext
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLabelLg
                font.variableAxes: Theme.axes(Theme.fontLabelLg, 420, 0)
                font.weight: chip.selected ? Font.DemiBold : Font.Medium
            }

            MouseArea {
                id: area

                anchors.fill: parent
                hoverEnabled: chips.enabled && chips.interactive
                enabled: chips.enabled && chips.interactive
                cursorShape: Qt.PointingHandCursor
                onClicked: chips.chosen(chip.modelData.key)
            }

            Behavior on color {
                enabled: !Theme.paletteSwap

                ColorAnimation {
                    duration: Theme.durShort
                }

            }

        }

    }

}
