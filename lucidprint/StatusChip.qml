import QtQuick
import qs
import qs.lucidui

// a printer's state in a word, coloured by how much it needs you
Rectangle {
    id: chip

    // { label, icon, tone } from PrinterCard.statusOf
    required property var status
    readonly property color ink: chip.status.tone === "bad" ? Theme.fgErrorContainer : (chip.status.tone === "busy" ? Theme.fgTertiaryContainer : Theme.text)

    width: row.implicitWidth + Theme.dp(24)
    height: Theme.dp(32)
    radius: height / 2
    color: chip.status.tone === "bad" ? Theme.errorContainer : (chip.status.tone === "busy" ? Theme.tertiaryContainer : Theme.surfaceHighest)

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Theme.dp(6)

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: chip.status.icon
            size: Theme.dp(17)
            fill: chip.status.tone === "ok" ? 0 : 1
            color: chip.ink
        }

        LText {
            anchors.verticalCenter: parent.verticalCenter
            role: "labelLarge"
            weight: 600
            color: chip.ink
            text: chip.status.label
        }

    }

}
