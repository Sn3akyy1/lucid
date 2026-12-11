import QtQuick
import QtQuick.Layouts
import qs
import qs.lucidui

ColumnLayout {
    id: grid
    required property var app
    property bool compact: false
    spacing: Theme.dp(16)
    RowLayout {
        Layout.fillWidth: true
        LText {
            text: I18n.tr("Per-core usage")
            role: "titleLarge"
            Layout.fillWidth: true
        }
        LText {
            text: I18n.tr("%1 logical cores", (grid.app.snapshot.coreIds || []).length)
            role: "labelLarge"
            color: Theme.subtext
        }
    }
    GridLayout {
        Layout.fillWidth: true
        columns: grid.width >= Theme.dp(1400) ? 6 : grid.width >= Theme.dp(720) ? 4 : 2
        columnSpacing: Theme.dp(8)
        rowSpacing: Theme.dp(8)
        Repeater {
            model: grid.app.snapshot.coreIds || []
            delegate: Rectangle {
                id: core
                required property string modelData
                required property int index
                readonly property real usage: (grid.app.snapshot.cores || [])[index] || 0
                readonly property real mhz: (grid.app.snapshot.coreFrequencies || {})[modelData] || 0
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: Theme.dp(grid.compact ? 120 : 180)
                radius: Theme.shapeLgInc
                color: core.usage >= 90 ? Theme.tertiaryContainer : Theme.surfaceContainer
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.dp(grid.compact ? 12 : 16)
                    spacing: Theme.dp(grid.compact ? 4 : 8)
                    RowLayout {
                        Layout.fillWidth: true
                        LText {
                            text: core.modelData.replace("cpu", "CPU ") // i18n-skip
                            role: "labelLarge"
                            color: Theme.subtext
                            Layout.fillWidth: true
                        } // i18n-skip
                        LText {
                            text: core.mhz > 0 ? grid.app.number(core.mhz / 1000, 2) + " GHz" : "—" // i18n-skip
                            role: "labelSmall"
                            color: Theme.subtext
                        }
                    }
                    LText {
                        text: grid.app.number(core.usage, 1) + "%"
                        role: grid.compact ? "headlineSmall" : "headlineMedium"
                        tabular: true
                    }
                    HistoryGraph {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        values: grid.app.history(core.modelData)
                        tint: core.usage >= 90 ? Theme.tertiary : Theme.primary
                    }
                }
            }
        }
    }
}
