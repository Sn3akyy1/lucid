import QtQuick
import qs
import qs.lucidui

// one cartridge: a ring with what is left in it, and whether that is enough
Rectangle {
    id: gauge

    // { name, level, colors } from printd
    required property var marker
    readonly property bool low: gauge.marker.level <= 20
    // the cartridge's own colour reads as which one it is; black, or one of
    // several colours, gets the accent so it shows on a dark surface
    readonly property color tint: {
        const c = gauge.marker.colors || [];
        if (c.length !== 1)
            return Theme.primary;

        const col = Qt.color(c[0]);
        return col.hslLightness < 0.25 ? Theme.text : col;
    }

    height: Theme.dp(80)
    radius: Theme.shapeLg
    color: Theme.surfaceHigh

    CircularProgress {
        id: ring

        x: Theme.dp(14)
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.dp(52)
        height: Theme.dp(52)
        value: gauge.marker.level / 100
        thickness: Theme.dp(6)
        wavy: false
        color: gauge.low ? Theme.warning : gauge.tint
        trackColor: Theme.surfaceHighest

        LText {
            anchors.centerIn: parent
            role: "labelLarge"
            weight: 700
            tabular: true
            text: gauge.marker.level
        }

    }

    Column {
        anchors.left: ring.right
        anchors.leftMargin: Theme.dp(14)
        anchors.right: parent.right
        anchors.rightMargin: Theme.dp(12)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.dp(2)

        LText {
            width: parent.width
            role: "titleMedium"
            weight: 600
            elide: Text.ElideRight
            text: gauge.marker.name || I18n.tr("Ink")
        }

        LText {
            width: parent.width
            role: "bodyMedium"
            color: gauge.low ? Theme.warning : Theme.subtext
            text: gauge.low ? I18n.tr("Running low") : I18n.tr("Plenty left")
        }

    }

}
