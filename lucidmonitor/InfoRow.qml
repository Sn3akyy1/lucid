import QtQuick
import qs
import qs.lucidui

Item {
    id: row
    property string label: ""
    property string value: ""
    implicitHeight: Math.max(labelText.implicitHeight, valueText.implicitHeight)
    LText {
        id: labelText
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width * 0.45 - Theme.dp(8))
        text: row.label
        color: Theme.subtext
        role: "bodyMedium"
        elide: Text.ElideRight
    }
    LText {
        id: valueText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width * 0.55 - Theme.dp(8))
        horizontalAlignment: Text.AlignRight
        text: row.value
        role: "bodyMedium"
        tabular: true
        elide: Text.ElideMiddle
    }
}
