import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs
import qs.lucidui

Controls.ScrollView {
    id: page
    required property var app
    contentWidth: availableWidth
    clip: true
    ColumnLayout {
        width: page.availableWidth
        spacing: Theme.dp(24)
        GridLayout {
            Layout.fillWidth: true
            columns: page.width >= Theme.dp(850) ? 4 : 2
            columnSpacing: Theme.dp(16)
            rowSpacing: Theme.dp(16)
            MetricCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: I18n.tr("Processor")
                icon: "memory"
                prominent: true
                utilization: page.app.snapshot.cpu || 0
                value: page.app.ready ? page.app.number(page.app.snapshot.cpu, 1) + "%" : "—"
                detail: I18n.tr("%1 logical cores", (page.app.snapshot.cores || []).length)
                history: page.app.histories.cpu
                onClicked: page.app.page = "cpu"
            }
            MetricCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: I18n.tr("Memory")
                icon: "memory_alt"
                utilization: page.app.percent(page.app.snapshot.memoryUsed, page.app.snapshot.memoryTotal)
                tint: Theme.secondary
                value: page.app.ready ? page.app.number(page.app.percent(page.app.snapshot.memoryUsed, page.app.snapshot.memoryTotal), 1) + "%" : "—"
                detail: page.app.bytes(page.app.snapshot.memoryUsed) + " / " + page.app.bytes(page.app.snapshot.memoryTotal)
                history: page.app.histories.memory
                onClicked: page.app.page = "memory"
            }
            MetricCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: I18n.tr("Storage")
                icon: "hard_drive"
                utilization: page.app.percent(page.app.snapshot.diskUsed, page.app.snapshot.diskUsed + page.app.snapshot.diskFree)
                tint: Theme.tertiary
                value: page.app.ready ? page.app.number(page.app.percent(page.app.snapshot.diskUsed, page.app.snapshot.diskUsed + page.app.snapshot.diskFree), 1) + "%" : "—"
                detail: I18n.tr("%1 free", page.app.bytes(page.app.snapshot.diskFree))
                history: page.app.histories.disk
                onClicked: page.app.page = "disks"
            }
            MetricCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                label: I18n.tr("Network")
                icon: "lan"
                value: page.app.ready ? "↓ " + page.app.rate(page.app.snapshot.down) : "—"
                detail: "↑ " + page.app.rate(page.app.snapshot.up)
                history: page.app.histories.down
                ceiling: Math.max(1024, ...page.app.histories.down)
                onClicked: page.app.page = "network"
            }
        }
        CoreGrid {
            Layout.fillWidth: true
            app: page.app
            compact: true
        }
        RowLayout {
            Layout.fillWidth: true
            LText {
                text: I18n.tr("Most active processes")
                role: "titleMedium"
                Layout.fillWidth: true
            }
            Button {
                text: I18n.tr("All processes")
                variant: "text"
                icon: "arrow_forward"
                onClicked: page.app.page = "processes"
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: topProcesses.implicitHeight + Theme.dp(24)
            color: Theme.surfaceLow
            radius: Theme.shapeLg
            ColumnLayout {
                id: topProcesses
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.dp(16)
                y: Theme.dp(12)
                spacing: Theme.dp(2)
                Repeater {
                    model: (page.app.snapshot.processes || []).slice().sort((a, b) => b.cpu - a.cpu || b.memory - a.memory).slice(0, 5)
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Theme.dp(46)
                        color: topHover.containsMouse ? Theme.surfaceHigh : "transparent"
                        radius: Theme.rad(10)
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: Theme.dp(8)
                            spacing: Theme.dp(12)
                            Icon {
                                name: "terminal"
                                size: Theme.dp(18)
                                color: Theme.primary
                            }
                            LText {
                                text: modelData.name
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            LText {
                                text: "PID " + modelData.pid // i18n-skip
                                color: Theme.subtext
                                Layout.preferredWidth: Theme.dp(90)
                                role: "bodySmall"
                            }
                            LText {
                                text: page.app.number(modelData.cpu, 1) + "%"
                                tabular: true
                                Layout.preferredWidth: Theme.dp(85)
                            }
                            LText {
                                text: page.app.bytes(modelData.memory)
                                tabular: true
                                color: Theme.subtext
                                Layout.preferredWidth: Theme.dp(100)
                            }
                        }
                        MouseArea {
                            id: topHover
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                page.app.select(modelData);
                                page.app.page = "processes";
                            }
                        }
                    }
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: machineInfo.implicitHeight + Theme.dp(40)
            color: Theme.surfaceLow
            radius: Theme.shapeLg
            ColumnLayout {
                id: machineInfo
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.dp(20)
                y: Theme.dp(20)
                spacing: Theme.dp(12)
                LText {
                    text: I18n.tr("This computer")
                    role: "titleMedium"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Operating system")
                    value: (page.app.snapshot.info || {}).os || "—"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Processor")
                    value: (page.app.snapshot.info || {}).cpuModel || "—"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Hostname")
                    value: (page.app.snapshot.info || {}).hostname || "—"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Kernel")
                    value: (page.app.snapshot.info || {}).kernel || "—"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Uptime")
                    value: page.app.duration(page.app.snapshot.uptime)
                }
            }
        }
    }
}
