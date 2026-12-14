import QtQuick
import QtQuick.Layouts
import qs
import qs.lucidui

Rectangle {
    id: card
    property string label: ""
    property string icon: ""
    property string value: ""
    property string detail: ""
    property var history: []
    property color tint: Theme.primary
    property real ceiling: 100
    property bool prominent: false
    property real utilization: -1
    readonly property color ink: prominent ? Theme.fgPrimaryContainer : Theme.text
    signal clicked
    color: prominent ? Theme.primaryContainer : Theme.surfaceContainer
    radius: interaction.pressed ? Theme.shapeLgInc : Theme.shapeXlInc
    implicitHeight: Theme.dp(264)
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label + ": " + value
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    Behavior on radius {
        NumberAnimation {
            duration: Theme.durFastSpatial
            easing.type: Easing.OutCubic
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.dp(24)
        spacing: Theme.dp(12)
        RowLayout {
            Layout.fillWidth: true
            Item {
                implicitWidth: Theme.dp(44)
                implicitHeight: Theme.dp(44)
                MaterialShape {
                    anchors.fill: parent
                    shape: card.prominent ? "cookie4" : "circle"
                    color: Theme.alpha(card.tint, 0.14)
                }
                Icon {
                    anchors.centerIn: parent
                    name: card.icon
                    size: Theme.dp(24)
                    color: card.prominent ? card.ink : card.tint
                }
            }
            LText {
                text: card.label
                role: "titleMedium"
                color: card.ink
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            CircularProgress {
                visible: card.utilization >= 0
                implicitWidth: Theme.dp(36)
                implicitHeight: Theme.dp(36)
                value: card.utilization / 100
                color: card.prominent ? card.ink : card.tint
                trackColor: Theme.alpha(color, 0.15)
            }
        }
        LText {
            text: card.value
            role: "displaySmall"
            color: card.ink
            tabular: true
            Layout.fillWidth: true
            fontSizeMode: Text.Fit
            minimumPixelSize: Theme.typeSize("titleLarge")
            elide: Text.ElideRight
        }
        LText {
            text: card.detail
            role: "bodyMedium"
            color: Theme.alpha(card.ink, 0.76)
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        HistoryGraph {
            Layout.fillWidth: true
            Layout.fillHeight: true
            values: card.history
            tint: card.prominent ? card.ink : card.tint
            ceiling: card.ceiling
        }
    }
    StateLayer {
        id: interaction
        radius: card.radius
        tint: card.ink
        onClicked: card.clicked()
    }
}
