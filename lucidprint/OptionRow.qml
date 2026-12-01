import QtQuick
import qs
import qs.lucidui

// a line of the options page: icon, what it is, a line under it, and its
// control on the right (or under it, when the window is too narrow for both)
Item {
    id: row

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool dim: false
    property bool divider: true
    default property alias control: slot.data
    readonly property bool stacked: slot.childrenRect.width > row.width * 0.55

    width: parent ? parent.width : 0
    implicitHeight: row.stacked ? texts.implicitHeight + slot.childrenRect.height + Theme.dp(40) : Math.max(Theme.dp(68), texts.implicitHeight + Theme.dp(28), slot.childrenRect.height + Theme.dp(24))

    Icon {
        id: glyph

        x: 0
        y: row.stacked ? Theme.dp(16) : (row.height - height) / 2
        name: row.icon
        color: row.dim ? Theme.subtextDim : Theme.fgPrimaryContainer
    }

    Column {
        id: texts

        anchors.left: glyph.right
        anchors.leftMargin: Theme.dp(16)
        anchors.right: row.stacked ? parent.right : slot.left
        anchors.rightMargin: row.stacked ? 0 : Theme.dp(16)
        y: row.stacked ? Theme.dp(14) : (row.height - height) / 2
        spacing: Theme.dp(2)

        LText {
            width: parent.width
            role: "bodyLarge"
            wrapMode: Text.Wrap
            text: row.title
        }

        LText {
            visible: row.subtitle !== ""
            width: parent.width
            role: "bodyMedium"
            color: Theme.subtext
            wrapMode: Text.Wrap
            text: row.subtitle
        }

    }

    Item {
        id: slot

        x: row.stacked ? texts.x : row.width - childrenRect.width
        y: row.stacked ? texts.y + texts.height + Theme.dp(12) : (row.height - childrenRect.height) / 2
        width: childrenRect.width
        height: childrenRect.height
    }

    Divider {
        visible: row.divider
        anchors.bottom: parent.bottom
        anchors.left: texts.left
        anchors.right: parent.right
    }

}
