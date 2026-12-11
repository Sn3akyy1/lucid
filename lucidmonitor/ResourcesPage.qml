import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs
import qs.lucidui

Controls.ScrollView {
    id: page
    required property var app
    readonly property var st: app.snapshot
    readonly property string mode: app.page
    onModeChanged: if (contentItem)
        contentItem.contentY = 0
    contentWidth: availableWidth
    clip: true
    ColumnLayout {
        width: page.availableWidth
        spacing: Theme.dp(16)

        GraphPanel {
            visible: page.mode !== "gpu"
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.dp(280)
            label: page.app.pageTitle
            value: {
                if (!page.app.ready)
                    return "—";
                if (page.mode === "cpu")
                    return page.app.number(page.st.cpu, 1) + "%";
                if (page.mode === "memory")
                    return page.app.bytes(page.st.memoryUsed) + " / " + page.app.bytes(page.st.memoryTotal);
                if (page.mode === "network")
                    return "↓ " + page.app.rate(page.st.down) + "   ↑ " + page.app.rate(page.st.up);
                return I18n.tr("Read %1 · Write %2", page.app.rate(page.app.diskRead), page.app.rate(page.app.diskWrite));
            }
            values: page.app.history(({
                    cpu: "cpu",
                    memory: "memory",
                    network: "down",
                    disks: "diskRead"
                })[page.mode])
            secondaryValues: page.mode === "network" ? page.app.history("up") : page.mode === "disks" ? page.app.history("diskWrite") : []
            ceiling: page.mode === "cpu" || page.mode === "memory" ? 100 : Math.max(1024, ...values, ...secondaryValues)
            detail: {
                if (page.mode === "cpu")
                    return I18n.tr("Whole-system utilization · %1 logical cores", (page.st.cores || []).length);
                if (page.mode === "memory")
                    return I18n.tr("Used memory excludes available caches.");
                if (page.mode === "network")
                    return I18n.tr("Download / upload · virtual interfaces can count traffic more than once.");
                return I18n.tr("Read / write throughput · physical block devices");
            }
        }

        CoreGrid {
            visible: page.mode === "cpu"
            Layout.fillWidth: true
            app: page.app
        }

        Rectangle {
            visible: page.mode === "cpu"
            Layout.fillWidth: true
            implicitHeight: cpuInfo.implicitHeight + Theme.dp(40)
            color: Theme.surfaceLow
            radius: Theme.shapeLg
            ColumnLayout {
                id: cpuInfo
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.dp(20)
                y: Theme.dp(20)
                spacing: Theme.dp(12)
                LText {
                    text: (page.st.info || {}).cpuModel || I18n.tr("Processor")
                    role: "titleMedium"
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Average frequency")
                    value: page.st.frequencies && page.st.frequencies.length ? page.app.number(page.st.frequencies.reduce((a, b) => a + b, 0) / page.st.frequencies.length / 1000, 2) + " GHz" : "—"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Temperature")
                    value: page.st.temperature !== null && page.st.temperature !== undefined ? page.app.number(page.st.temperature, 0) + " °C" : I18n.tr("Not available")
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Load average · 1 / 5 / 15 min")
                    value: (page.st.loads || []).map(v => page.app.number(v, 2)).join(" / ")
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Architecture")
                    value: (page.st.info || {}).architecture || "—"
                }
                InfoRow {
                    Layout.fillWidth: true
                    label: I18n.tr("Threads")
                    value: page.app.number((page.st.processes || []).reduce((sum, p) => sum + p.threads, 0), 0)
                }
            }
        }

        Rectangle {
            visible: page.mode === "memory"
            Layout.fillWidth: true
            implicitHeight: memoryInfo.implicitHeight + Theme.dp(40)
            color: Theme.surfaceLow
            radius: Theme.shapeLg
            ColumnLayout {
                id: memoryInfo
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.dp(20)
                y: Theme.dp(20)
                spacing: Theme.dp(14)
                LText {
                    text: I18n.tr("Memory breakdown")
                    role: "titleMedium"
                }
                Repeater {
                    model: [
                        {
                            label: I18n.tr("Total"),
                            value: page.st.memoryTotal
                        },
                        {
                            label: I18n.tr("In use"),
                            value: page.st.memoryUsed
                        },
                        {
                            label: I18n.tr("Available"),
                            value: page.st.memoryAvailable
                        },
                        {
                            label: I18n.trc("memory", "Free"),
                            value: page.st.memoryFree
                        },
                        {
                            label: I18n.tr("Cached"),
                            value: page.st.memoryCached
                        },
                        {
                            label: I18n.tr("Buffers"),
                            value: page.st.memoryBuffers
                        },
                        {
                            label: I18n.tr("Shared"),
                            value: page.st.memoryShared
                        },
                        {
                            label: I18n.tr("Kernel slab"),
                            value: page.st.memorySlab
                        }
                    ]
                    delegate: InfoRow {
                        required property var modelData
                        Layout.fillWidth: true
                        label: modelData.label
                        value: page.app.bytes(modelData.value)
                    }
                }
                LText {
                    text: I18n.tr("These categories overlap and should not be added together.")
                    color: Theme.subtext
                    role: "bodySmall"
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
            }
        }
        GraphPanel {
            visible: page.mode === "memory"
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.dp(190)
            label: I18n.tr("Swap")
            tint: Theme.tertiary
            value: page.app.bytes(page.st.swapUsed) + " / " + page.app.bytes(page.st.swapTotal)
            values: page.app.history("swap")
            detail: page.st.swapTotal > 0 ? I18n.tr("Swap utilization") : I18n.tr("No swap configured")
        }

        LText {
            visible: page.mode === "disks"
            text: I18n.tr("Mounted filesystems")
            role: "titleMedium"
        }
        Repeater {
            model: page.mode === "disks" ? (page.st.volumes || []) : []
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: volumeInfo.implicitHeight + Theme.dp(36)
                color: Theme.surfaceLow
                radius: Theme.shapeLg
                ColumnLayout {
                    id: volumeInfo
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Theme.dp(18)
                    y: Theme.dp(18)
                    spacing: Theme.dp(10)
                    RowLayout {
                        Icon {
                            name: "hard_drive"
                            color: Theme.primary
                            size: Theme.dp(22)
                        }
                        LText {
                            text: modelData.path
                            role: "titleMedium"
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                        }
                        LText {
                            text: page.app.bytes(modelData.free) + " " + I18n.tr("free")
                            color: Theme.subtext
                        }
                    }
                    LinearProgress {
                        Layout.fillWidth: true
                        value: page.app.percent(modelData.used, modelData.used + modelData.free) / 100
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: modelData.device + " · " + modelData.filesystem
                        value: page.app.bytes(modelData.used) + " / " + page.app.bytes(modelData.total)
                    }
                }
            }
        }
        LText {
            visible: page.mode === "disks"
            text: I18n.tr("Block devices")
            role: "titleMedium"
        }
        Repeater {
            model: page.mode === "disks" ? (page.st.disks || []) : []
            delegate: GraphPanel {
                required property var modelData
                Layout.fillWidth: true
                label: modelData.name + (modelData.model ? " · " + modelData.model : "")
                value: page.app.number(modelData.busy, 1) + "% " + I18n.tr("busy")
                values: page.app.history("disk:" + modelData.name + ":read")
                secondaryValues: page.app.history("disk:" + modelData.name + ":write")
                ceiling: Math.max(1024, ...values, ...secondaryValues)
                detail: I18n.tr("Read %1 · Write %2", page.app.rate(modelData.read), page.app.rate(modelData.write))
            }
        }

        Repeater {
            model: page.mode === "network" ? (page.st.interfaces || []) : []
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: interfaceInfo.implicitHeight + Theme.dp(40)
                color: Theme.surfaceLow
                radius: Theme.shapeLg
                ColumnLayout {
                    id: interfaceInfo
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Theme.dp(20)
                    y: Theme.dp(20)
                    spacing: Theme.dp(12)
                    RowLayout {
                        Icon {
                            name: "lan"
                            color: Theme.primary
                            size: Theme.dp(22)
                        }
                        LText {
                            text: modelData.name
                            role: "titleMedium"
                            Layout.fillWidth: true
                        }
                        LText {
                            text: modelData.state === "up" ? I18n.tr("Connected") : modelData.state === "down" ? I18n.tr("Disconnected") : I18n.tr("Unknown")
                            color: Theme.subtext
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: Theme.dp(95)
                        HistoryGraph {
                            anchors.fill: parent
                            values: page.app.history("net:" + modelData.name + ":down")
                            ceiling: Math.max(1024, ...page.app.history("net:" + modelData.name + ":down"), ...page.app.history("net:" + modelData.name + ":up"))
                        }
                        HistoryGraph {
                            anchors.fill: parent
                            tint: Theme.tertiary
                            values: page.app.history("net:" + modelData.name + ":up")
                            ceiling: Math.max(1024, ...page.app.history("net:" + modelData.name + ":down"), ...page.app.history("net:" + modelData.name + ":up"))
                        }
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Download / upload")
                        value: page.app.rate(modelData.down) + " / " + page.app.rate(modelData.up)
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Received / sent since boot")
                        value: page.app.bytes(modelData.received) + " / " + page.app.bytes(modelData.sent)
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("MAC address")
                        value: modelData.address || "—"
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Errors / dropped packets")
                        value: page.app.number(modelData.errors, 0) + " / " + page.app.number(modelData.dropped, 0)
                    }
                }
            }
        }

        LText {
            visible: page.mode === "gpu" && !(page.st.gpus || []).length
            text: I18n.tr("No graphics devices detected.")
            color: Theme.subtext
        }
        Repeater {
            model: page.mode === "gpu" ? (page.st.gpus || []) : []
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: gpuInfo.implicitHeight + Theme.dp(40)
                color: Theme.surfaceLow
                radius: Theme.shapeLg
                ColumnLayout {
                    id: gpuInfo
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: Theme.dp(20)
                    y: Theme.dp(20)
                    spacing: Theme.dp(16)
                    LText {
                        text: modelData.name
                        role: "titleLarge"
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Driver")
                        value: modelData.driver || "—"
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Utilization")
                        value: modelData.usage !== null ? page.app.number(modelData.usage, 1) + "%" : I18n.tr("Not available")
                    }
                    HistoryGraph {
                        visible: modelData.usage !== null
                        Layout.fillWidth: true
                        implicitHeight: Theme.dp(130)
                        values: page.app.history("gpu:" + modelData.name)
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Video memory")
                        value: modelData.memoryTotal !== null ? page.app.bytes(modelData.memoryUsed) + " / " + page.app.bytes(modelData.memoryTotal) : I18n.tr("Shared system memory")
                    }
                    InfoRow {
                        Layout.fillWidth: true
                        label: I18n.tr("Temperature")
                        value: modelData.temperature !== null ? page.app.number(modelData.temperature, 0) + " °C" : I18n.tr("Not available")
                    }
                    LText {
                        visible: modelData.usage === null
                        text: I18n.tr("The graphics driver does not expose utilization counters.")
                        color: Theme.subtext
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
        Item {
            Layout.preferredHeight: Theme.dp(4)
        }
    }
}
