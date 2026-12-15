import QtQuick
import Quickshell
import qs
import qs.lucidui

BarPill {
    id: root

    readonly property int barCount: 14
    readonly property int panelBarCount: 32

    compactWidth: visRow.implicitWidth + Theme.barDp(24)
    panelWidth: Theme.dp(320)
    panelHeight: panelCol.implicitHeight + Theme.dp(32)
    popupAlign: "left"

    Component.onCompleted: Cava.want("bar-vis-pill", root.expanded ? panelBarCount : barCount)
    Component.onDestruction: Cava.drop("bar-vis-pill")
    onExpandedChanged: Cava.want("bar-vis-pill", root.expanded ? panelBarCount : barCount)

    compactContent: [
        Row {
            id: visRow

            anchors.centerIn: parent
            height: Theme.barDp(20)
            spacing: Theme.barDp(2)

            Repeater {
                model: root.barCount

                Rectangle {
                    required property int index
                    readonly property real level: {
                        const lv = Cava.levels;
                        if (!lv || lv.length === 0)
                            return 0;
                        const idx = Math.min(lv.length - 1, Math.floor(index * lv.length / root.barCount));
                        return Math.max(0, Math.min(1, lv[idx] || 0));
                    }

                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.barDp(2)
                    height: Math.max(Theme.barDp(3), Math.round(level * Theme.barDp(20)))
                    radius: Theme.barDp(1)
                    color: Theme.accent
                }
            }
        }
    ]

    panelContent: [
        Column {
            id: panelCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.dp(16)
            spacing: Theme.dp(12)

            Row {
                width: parent.width

                Row {
                    width: parent.width - statusBadge.implicitWidth
                    spacing: Theme.dp(6)
                    anchors.verticalCenter: parent.verticalCenter

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "graphic_eq"
                        size: Theme.dp(18)
                        fill: 1
                        color: Theme.accent
                    }

                    LText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleMedium"
                        weight: 640
                        color: Theme.text
                        text: "Visualizer"
                    }
                }

                LText {
                    id: statusBadge

                    anchors.verticalCenter: parent.verticalCenter
                    role: "labelMedium"
                    color: Cava.active ? Theme.accent : Theme.subtext
                    text: Cava.active ? "Live" : "Idle"
                }
            }

            Rectangle {
                width: parent.width
                height: Theme.dp(96)
                radius: Theme.radiusMd
                color: Theme.alpha(Theme.text, 0.05)

                Row {
                    anchors.centerIn: parent
                    height: Theme.dp(72)
                    spacing: Theme.dp(3)

                    Repeater {
                        model: root.panelBarCount

                        Rectangle {
                            required property int index
                            readonly property real level: {
                                const lv = Cava.levels;
                                if (!lv || lv.length === 0)
                                    return 0;
                                const idx = Math.min(lv.length - 1, Math.floor(index * lv.length / root.panelBarCount));
                                return Math.max(0, Math.min(1, lv[idx] || 0));
                            }

                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.dp(4)
                            height: Math.max(Theme.dp(4), Math.round(level * Theme.dp(72)))
                            radius: Theme.dp(2)
                            color: Theme.accent
                        }
                    }
                }
            }
        }
    ]
}
