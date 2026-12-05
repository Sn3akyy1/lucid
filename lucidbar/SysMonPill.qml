import QtQuick
import Quickshell
import qs
import qs.lucidui

BarPill {
    id: root

    compactWidth: sysRow.implicitWidth + Theme.barDp(22)
    panelWidth: Theme.dp(320)
    panelHeight: panelCol.implicitHeight + Theme.dp(32)

    Component.onCompleted: Sys.hold("bar-sysmon", true, 2000)
    Component.onDestruction: Sys.hold("bar-sysmon", false)

    function fmtRate(bps) {
        if (bps < 1024)
            return Math.round(bps) + " B/s";
        if (bps < 1024 * 1024)
            return (bps / 1024).toFixed(1) + " KB/s";
        return (bps / (1024 * 1024)).toFixed(1) + " MB/s";
    }

    function fmtUptime(sec) {
        if (sec < 0)
            return "";
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        return h > 0 ? (h + "h " + m + "m") : (m + "m");
    }

    compactContent: [
        Row {
            id: sysRow

            anchors.centerIn: parent
            spacing: Theme.barDp(10)

            // CPU %
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.barDp(4)

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "memory"
                    size: Theme.barDp(15)
                    fill: 1
                    color: Sys.cpu >= 0.85 ? Theme.error : Theme.accent
                }

                LText {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "labelLarge"
                    size: Theme.barFs(13)
                    weight: 600
                    color: Theme.text
                    text: Math.round(Sys.cpu * 100) + "%"
                }
            }

            // CPU Temp
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.barDp(3)

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "thermostat"
                    size: Theme.barDp(15)
                    fill: 1
                    color: Sys.temp >= 80 ? Theme.error : Theme.accent
                }

                LText {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "labelLarge"
                    size: Theme.barFs(13)
                    weight: 600
                    color: Sys.temp >= 80 ? Theme.error : Theme.text
                    text: Sys.temp >= 0 ? Math.round(Sys.temp) + "°C" : "--°C"
                }
            }

            // RAM %
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.barDp(4)

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "memory_alt"
                    size: Theme.barDp(15)
                    fill: 1
                    color: Sys.ram >= 0.85 ? Theme.error : Theme.accent
                }

                LText {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "labelLarge"
                    size: Theme.barFs(13)
                    weight: 600
                    color: Theme.text
                    text: Math.round(Sys.ram * 100) + "%"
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

            // Header
            Row {
                width: parent.width

                LText {
                    width: parent.width - uptimeText.implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    role: "titleMedium"
                    weight: 640
                    color: Theme.text
                    text: "System"
                }

                LText {
                    id: uptimeText

                    anchors.verticalCenter: parent.verticalCenter
                    role: "labelMedium"
                    color: Theme.subtext
                    text: root.fmtUptime(Sys.uptime) !== "" ? "Up " + root.fmtUptime(Sys.uptime) : ""
                }
            }

            // CPU Card
            Rectangle {
                width: parent.width
                height: cpuCol.implicitHeight + Theme.dp(20)
                radius: Theme.radiusMd
                color: Theme.alpha(Theme.text, 0.05)

                Column {
                    id: cpuCol

                    anchors.fill: parent
                    anchors.margins: Theme.dp(10)
                    spacing: Theme.dp(6)

                    Row {
                        width: parent.width

                        Row {
                            width: parent.width - cpuMeta.implicitWidth
                            spacing: Theme.dp(6)
                            anchors.verticalCenter: parent.verticalCenter

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "memory"
                                size: Theme.dp(16)
                                fill: 1
                                color: Sys.cpu >= 0.85 ? Theme.error : Theme.accent
                            }

                            LText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "labelLarge"
                                weight: 600
                                color: Theme.text
                                text: "CPU"
                            }
                        }

                        LText {
                            id: cpuMeta

                            anchors.verticalCenter: parent.verticalCenter
                            role: "labelMedium"
                            color: Sys.temp >= 80 ? Theme.error : Theme.subtext
                            text: Math.round(Sys.cpu * 100) + "%"
                                  + (Sys.cpuMhz > 0 ? "  •  " + (Sys.cpuMhz / 1000).toFixed(2) + " GHz" : "")
                                  + (Sys.temp >= 0 ? "  •  " + Math.round(Sys.temp) + "°C" : "")
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Theme.dp(6)
                        radius: Theme.dp(3)
                        color: Theme.alpha(Theme.text, 0.1)

                        Rectangle {
                            width: Math.max(Theme.dp(6), parent.width * Math.max(0, Math.min(1, Sys.cpu)))
                            height: parent.height
                            radius: parent.radius
                            color: Sys.cpu >= 0.85 ? Theme.error : Theme.accent

                            Behavior on width {
                                NumberAnimation {
                                    duration: 250
                                }
                            }
                        }
                    }
                }
            }

            // RAM Card
            Rectangle {
                width: parent.width
                height: ramCol.implicitHeight + Theme.dp(20)
                radius: Theme.radiusMd
                color: Theme.alpha(Theme.text, 0.05)

                Column {
                    id: ramCol

                    anchors.fill: parent
                    anchors.margins: Theme.dp(10)
                    spacing: Theme.dp(6)

                    Row {
                        width: parent.width

                        Row {
                            width: parent.width - ramMeta.implicitWidth
                            spacing: Theme.dp(6)
                            anchors.verticalCenter: parent.verticalCenter

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "memory_alt"
                                size: Theme.dp(16)
                                fill: 1
                                color: Sys.ram >= 0.85 ? Theme.error : Theme.accent
                            }

                            LText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "labelLarge"
                                weight: 600
                                color: Theme.text
                                text: "Memory"
                            }
                        }

                        LText {
                            id: ramMeta

                            anchors.verticalCenter: parent.verticalCenter
                            role: "labelMedium"
                            color: Theme.subtext
                            text: Math.round(Sys.ram * 100) + "%  •  " + Sys.ramUsedGb.toFixed(1) + " / " + Sys.ramTotalGb.toFixed(1) + " GB"
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Theme.dp(6)
                        radius: Theme.dp(3)
                        color: Theme.alpha(Theme.text, 0.1)

                        Rectangle {
                            width: Math.max(Theme.dp(6), parent.width * Math.max(0, Math.min(1, Sys.ram)))
                            height: parent.height
                            radius: parent.radius
                            color: Sys.ram >= 0.85 ? Theme.error : Theme.accent

                            Behavior on width {
                                NumberAnimation {
                                    duration: 250
                                }
                            }
                        }
                    }
                }
            }

            // Disk & Network footer
            Row {
                width: parent.width
                spacing: Theme.dp(8)

                Rectangle {
                    width: (parent.width - Theme.dp(8)) / 2
                    height: diskRow.implicitHeight + Theme.dp(14)
                    radius: Theme.radiusMd
                    color: Theme.alpha(Theme.text, 0.05)

                    Row {
                        id: diskRow

                        anchors.centerIn: parent
                        spacing: Theme.dp(6)

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "hard_drive"
                            size: Theme.dp(15)
                            fill: 1
                            color: Theme.accent
                        }

                        LText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "labelMedium"
                            color: Theme.text
                            text: Math.round(Sys.disk * 100) + "%  (" + Sys.diskFreeGb.toFixed(0) + "G free)"
                        }
                    }
                }

                Rectangle {
                    width: (parent.width - Theme.dp(8)) / 2
                    height: netRow.implicitHeight + Theme.dp(14)
                    radius: Theme.radiusMd
                    color: Theme.alpha(Theme.text, 0.05)

                    Row {
                        id: netRow

                        anchors.centerIn: parent
                        spacing: Theme.dp(6)

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "speed"
                            size: Theme.dp(15)
                            fill: 1
                            color: Theme.accent
                        }

                        LText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "labelMedium"
                            color: Theme.text
                            text: "↓ " + root.fmtRate(Sys.netDown)
                        }
                    }
                }
            }
        }
    ]
}
