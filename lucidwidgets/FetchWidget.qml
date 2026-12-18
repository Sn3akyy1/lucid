import QtQuick
import Quickshell
import qs
import qs.lucidui
import qs.lucidprefs as LP

// the machine at a glance, the way a fetch script prints it
WidgetBody {
    id: w

    readonly property var sample: ({
        "os": I18n.tr("Arch Linux"),
        "kernel": "6.12.1-arch1-1",
        "host": "lucid",
        "user": "you",
        "shell": "fish",
        "cpuModel": I18n.tr("Intel Core i5-1135G7"),
        "cores": "8",
        "gpuModel": I18n.tr("Intel Iris Xe Graphics"),
        "packages": "1042",
        "model": I18n.tr("Laptop")
    })
    readonly property var info: w.preview ? w.sample : Sys.info
    readonly property real up: w.preview ? 186000 : Sys.uptime
    readonly property string memText: w.preview ? "9.8 / 15.5 GB" : (Sys.ramTotalGb > 0 ? Sys.ramUsedGb.toFixed(1) + " / " + Sys.ramTotalGb.toFixed(1) + " GB" : "")
    readonly property var rows: {
        var i = w.info || {};
        var out = [];
        function add(icon, key, value) {
            if (value)
                out.push({
                "icon": icon,
                "key": key,
                "value": value
            });

        }
        add("computer", "OS", i.os);
        add("deployed_code", I18n.tr("Kernel"), i.kernel);
        add("schedule", I18n.tr("Uptime"), Sys.duration(w.up));
        add("inventory_2", I18n.tr("Packages"), i.packages ? (i.pkgmanager ? I18n.tr("%1 (%2)", i.packages, i.pkgmanager) : i.packages) : "");
        add("terminal", I18n.tr("Shell"), i.shell);
        add("dashboard", "WM", I18n.tr("Hyprland"));
        add("memory", "CPU", i.cpuModel ? i.cpuModel + (i.cores ? " ×" + i.cores : "") : "");
        add("developer_board", "GPU", i.gpuModel);
        add("memory_alt", I18n.tr("Memory"), w.memText);
        return out;
    }
    readonly property var swatches: [Theme.primary, Theme.secondary, Theme.tertiary, Theme.error, Theme.primaryContainer, Theme.secondaryContainer, Theme.tertiaryContainer, Theme.surfaceHighest]

    defaultTone: "surface"
    Component.onCompleted: {
        if (!w.preview)
            Sys.hold("fetch-" + w.uid, true, 5000);

    }
    Component.onDestruction: Sys.hold("fetch-" + w.uid, false)

    // card: the mark and who you are, then a labelled list
    Item {
        visible: w.variant === "card"
        anchors.fill: parent
        anchors.margins: Theme.dp(18)

        Row {
            id: cardHead

            spacing: Theme.dp(14)

            LP.LucidaMark {
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.dp(46)
                height: Theme.dp(46)
                strokeWidth: Theme.dp(2)
                ringColor: w.inkAccent
                starColor: w.ink
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: -Theme.dp(3)

                LText {
                    role: "titleMedium"
                    weight: 640
                    color: w.ink
                    text: (w.info.user || "") + "@" + (w.info.host || "")
                }

                LText {
                    role: "labelMedium"
                    color: w.inkDim
                    text: I18n.tr("Lucid on ") + (w.info.os || I18n.tr("Linux"))
                }

            }

        }

        Column {
            anchors.top: cardHead.bottom
            anchors.topMargin: Theme.dp(14)
            width: parent.width
            spacing: Theme.dp(5)

            Repeater {
                model: w.rows.slice(1)

                Item {
                    id: fr

                    required property var modelData

                    width: parent.width
                    height: Theme.dp(20)

                    Icon {
                        id: frIcon

                        anchors.verticalCenter: parent.verticalCenter
                        name: fr.modelData.icon
                        size: Theme.dp(16)
                        fill: 1
                        color: w.inkAccent
                    }

                    LText {
                        id: frKey

                        anchors.left: frIcon.right
                        anchors.leftMargin: Theme.dp(10)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.dp(70)
                        role: "labelLarge"
                        color: w.inkDim
                        text: fr.modelData.key
                    }

                    LText {
                        anchors.left: frKey.right
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyMedium"
                        color: w.ink
                        text: fr.modelData.value
                        elide: Text.ElideRight
                    }

                }

            }

        }

        Row {
            anchors.bottom: parent.bottom
            spacing: Theme.dp(4)

            Repeater {
                model: w.swatches

                Rectangle {
                    required property color modelData
                    required property int index

                    width: Theme.dp(22)
                    height: Theme.dp(14)
                    topLeftRadius: index === 0 ? Theme.dp(7) : Theme.dp(3)
                    bottomLeftRadius: index === 0 ? Theme.dp(7) : Theme.dp(3)
                    topRightRadius: index === w.swatches.length - 1 ? Theme.dp(7) : Theme.dp(3)
                    bottomRightRadius: index === w.swatches.length - 1 ? Theme.dp(7) : Theme.dp(3)
                    color: modelData
                }

            }

        }

    }

    // terminal: a prompt and the fetch printed under it in mono
    Item {
        visible: w.variant === "terminal"
        anchors.fill: parent
        anchors.margins: Theme.dp(16)

        Column {
            width: parent.width
            spacing: Theme.dp(2)

            Text {
                font.family: "monospace"
                font.pixelSize: Theme.dp(13)
                color: w.inkDim
                textFormat: Text.StyledText
                text: "<font color='" + Theme.toHex(w.inkAccent) + "'>❯</font> lucidfetch" // i18n-skip: markup
            }

            Item {
                width: 1
                height: Theme.dp(6)
            }

            Text {
                font.family: "monospace"
                font.pixelSize: Theme.dp(13)
                font.bold: true
                color: w.inkAccent
                text: (w.info.user || "") + "@" + (w.info.host || "")
            }

            Text {
                font.family: "monospace"
                font.pixelSize: Theme.dp(13)
                color: w.inkFaint
                text: "─".repeat(Math.max(4, ((w.info.user || "") + "@" + (w.info.host || "")).length))
            }

            Repeater {
                model: w.rows

                Text {
                    required property var modelData

                    width: parent.width
                    font.family: "monospace"
                    font.pixelSize: Theme.dp(13)
                    color: w.ink
                    elide: Text.ElideRight
                    textFormat: Text.StyledText
                    text: "<font color='" + Theme.toHex(w.inkAccent) + "'><b>" + modelData.key + "</b></font>: " + String(modelData.value).replace(/&/g, I18n.tr("&amp;")).replace(/</g, I18n.tr("&lt;")) // i18n-skip: markup
                }

            }

        }

        Row {
            anchors.bottom: parent.bottom
            spacing: 0

            Repeater {
                model: w.swatches

                Rectangle {
                    required property color modelData

                    width: Theme.dp(20)
                    height: Theme.dp(12)
                    color: modelData
                }

            }

        }

    }

}
