import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs
import qs.lucidui

Item {
    id: item
    property string text: ""
    property string icon: ""
    property bool selected: false
    signal clicked
    implicitHeight: Theme.dp(76)
    implicitWidth: Theme.dp(88)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    ColumnLayout {
        anchors.fill: parent
        spacing: Theme.dp(4)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theme.dp(64)
            implicitHeight: Theme.dp(36)
            radius: Theme.pill(height)
            color: item.selected ? Theme.secondaryContainer : "transparent"
            Behavior on color {
                enabled: !Theme.paletteSwap
                ColorAnimation {
                    duration: Theme.durFastEffects
                }
            }
            Icon {
                anchors.centerIn: parent
                name: item.icon
                size: Theme.dp(24)
                fill: item.selected ? 1 : 0
                color: item.selected ? Theme.fgSecondaryContainer : Theme.subtext
            }
        }
        LText {
            text: item.text
            role: "labelMedium"
            weight: item.selected ? 650 : 500
            color: item.selected ? Theme.text : Theme.subtext
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        Item {
            Layout.fillHeight: true
        }
    }
    StateLayer {
        id: interaction
        radius: Theme.shapeLg
        tint: Theme.primary
        onClicked: item.clicked()
    }
    Controls.ToolTip.visible: interaction.containsMouse
    Controls.ToolTip.text: item.text
}
