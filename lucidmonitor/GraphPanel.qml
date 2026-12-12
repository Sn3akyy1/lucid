import QtQuick
import QtQuick.Layouts
import qs
import qs.lucidui

Rectangle {
    id: panel
    property string label: ""
    property string value: ""
    property string detail: ""
    property var values: []
    property var secondaryValues: []
    property color tint: Theme.primary
    property real ceiling: 100
    implicitHeight: Theme.dp(230)
    radius: Theme.shapeXlInc
    color: Theme.surfaceContainer
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.dp(24)
        spacing: Theme.dp(10)
        RowLayout {
            LText {
                text: panel.label
                role: "titleLarge"
                Layout.fillWidth: true
            }
            LText {
                text: panel.value
                role: "headlineMedium"
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                fontSizeMode: Text.Fit
                minimumPixelSize: Theme.typeSize("titleSmall")
                tabular: true
                color: panel.tint
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            HistoryGraph {
                anchors.fill: parent
                values: panel.values
                tint: panel.tint
                ceiling: panel.ceiling
            }
            HistoryGraph {
                anchors.fill: parent
                values: panel.secondaryValues
                tint: Theme.tertiary
                ceiling: panel.ceiling
            }
        }
        LText {
            text: panel.detail
            role: "bodySmall"
            color: Theme.subtext
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }
}
