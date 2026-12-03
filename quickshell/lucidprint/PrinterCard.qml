import QtQuick
import qs
import qs.lucidui

// one printer. `big` is the one you use most: its state, its ink and its two
// actions; the rest are a line each that opens their options
Rectangle {
    id: card

    required property var printer
    required property var app
    required property var win
    property bool big: true
    readonly property var status: card.statusOf(card.printer)

    // what to say about it: { label, icon, tone: "ok" | "busy" | "warn" | "bad", help }
    function statusOf(p) {
        const r = p.reason;
        if (p.stalled && !r)
            return {
            "label": I18n.tr("Stopped?"),
            "icon": "help",
            "tone": "warn",
            "help": I18n.tr("It has not moved for a minute. Is its orange lamp flashing?")
        };

        if (r === "media-empty" || r === "media-needed")
            return {
            "label": I18n.tr("Out of paper"),
            "icon": "error",
            "tone": "bad",
            "help": I18n.tr("Put paper in the tray; printing carries on by itself.")
        };

        if (r === "media-jam")
            return {
            "label": I18n.tr("Paper jammed"),
            "icon": "error",
            "tone": "bad",
            "help": I18n.tr("Open the printer and gently pull out the stuck sheet.")
        };

        if (r === "door-open" || r === "cover-open")
            return {
            "label": I18n.tr("A cover is open"),
            "icon": "error",
            "tone": "bad",
            "help": I18n.tr("Close the printer's cover to carry on.")
        };

        if (r === "marker-supply-empty" || r === "toner-empty")
            return {
            "label": I18n.tr("Out of ink"),
            "icon": "water_drop",
            "tone": "bad",
            "help": I18n.tr("Change the cartridge that ran out to carry on.")
        };

        if (r === "offline")
            return {
            "label": I18n.tr("Not connected"),
            "icon": "error",
            "tone": "bad",
            "help": p.kind === "usb" ? I18n.tr("Check that it is switched on and its cable is plugged in.") : I18n.tr("Check that it is switched on and on the same network.")
        };

        if (p.state === "stopped")
            return {
            "label": I18n.tr("Paused"),
            "icon": "pause",
            "tone": "warn",
            "help": p.message
        };

        const low = r === "marker-supply-low" || r === "toner-low" ? I18n.tr("Ink is running low; prints may come out faded.") : (r === "media-low" ? I18n.tr("Paper is running low.") : "");
        if (p.state === "printing")
            return {
            "label": I18n.tr("Printing"),
            "icon": "print",
            "tone": "busy",
            "help": low
        };

        return {
            "label": I18n.tr("Ready"),
            "icon": "check_circle",
            "tone": low ? "warn" : "ok",
            "help": low
        };
    }

    function where(p) {
        const how = p.kind === "usb" ? I18n.tr("Connected by USB") : (p.kind === "network" ? (p.host ? I18n.tr("On the network · %1").arg(p.host) : I18n.tr("On the network")) : p.uri.split(":")[0]);
        return p.isDefault ? I18n.tr("%1 · Used first").arg(how) : how;
    }

    width: parent ? parent.width : 0
    implicitHeight: card.big ? bigCol.implicitHeight + Theme.dp(44) : Theme.dp(76)
    radius: card.big ? Theme.shapeXl : Theme.shapeLgInc
    color: card.big ? Theme.surfaceContainer : Theme.surfaceLow

    // ---- the one in front
    Column {
        id: bigCol

        visible: card.big
        x: Theme.dp(22)
        y: Theme.dp(22)
        width: card.width - Theme.dp(44)
        spacing: Theme.dp(18)

        Item {
            width: parent.width
            height: Theme.dp(56)

            Rectangle {
                id: badge

                width: Theme.dp(56)
                height: Theme.dp(56)
                radius: Theme.shapeLg
                color: Theme.surfaceHigh

                Icon {
                    anchors.centerIn: parent
                    name: "print"
                    size: Theme.dp(30)
                    color: Theme.fgPrimaryContainer
                }

            }

            Column {
                anchors.left: badge.right
                anchors.leftMargin: Theme.dp(14)
                anchors.right: chip.left
                anchors.rightMargin: Theme.dp(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(2)

                LText {
                    width: parent.width
                    role: "titleLarge"
                    weight: 600
                    elide: Text.ElideRight
                    text: card.printer.info
                }

                LText {
                    width: parent.width
                    role: "bodyMedium"
                    color: Theme.subtext
                    elide: Text.ElideRight
                    text: card.where(card.printer)
                }

            }

            StatusChip {
                id: chip

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                status: card.status
            }

        }

        // the ink, when the printer says how much is left
        Flow {
            visible: card.printer.markers.length > 0
            width: parent.width
            spacing: Theme.dp(12)

            Repeater {
                model: card.printer.markers

                delegate: InkGauge {
                    required property var modelData

                    marker: modelData
                    width: Math.max(Theme.dp(180), (bigCol.width - Theme.dp(12)) / Math.min(2, card.printer.markers.length))
                }

            }

        }

        Rectangle {
            visible: card.status.help !== "" && card.status.tone !== "ok"
            width: parent.width
            height: helpText.implicitHeight + Theme.dp(28)
            radius: Theme.shapeLg
            color: card.status.tone === "bad" ? Theme.errorContainer : Theme.surfaceHigh

            Icon {
                id: helpIcon

                x: Theme.dp(16)
                anchors.verticalCenter: parent.verticalCenter
                name: card.status.icon
                fill: 1
                color: card.status.tone === "bad" ? Theme.fgErrorContainer : Theme.warning
            }

            LText {
                id: helpText

                anchors.left: helpIcon.right
                anchors.leftMargin: Theme.dp(12)
                anchors.right: parent.right
                anchors.rightMargin: Theme.dp(16)
                anchors.verticalCenter: parent.verticalCenter
                role: "bodyLarge"
                wrapMode: Text.Wrap
                color: card.status.tone === "bad" ? Theme.fgErrorContainer : Theme.text
                text: card.status.help
            }

        }

        Flow {
            width: parent.width
            spacing: Theme.dp(10)

            // something is wrong: what the printer's lamps say comes first
            Button {
                visible: card.printer.stalled || card.status.tone === "bad"
                variant: "filled"
                size: "m"
                icon: "help"
                text: I18n.tr("What is it saying?")
                onClicked: card.win.go("lamp", card.printer.name)
            }

            Button {
                variant: "tonal"
                size: "m"
                icon: "description"
                text: I18n.tr("Print a test page")
                onClicked: card.app.testPage(card.printer, (m) => {
                    card.win.toast(m.ok ? I18n.tr("Test page sent to %1").arg(card.printer.info) : card.win.trouble(m));
                })
            }

            Button {
                variant: "outlined"
                size: "m"
                icon: "tune"
                text: I18n.tr("Options")
                onClicked: card.win.go("options", card.printer.name)
            }

        }

    }

    // ---- the others, a line each
    Item {
        visible: !card.big
        anchors.fill: parent

        StateLayer {
            anchors.fill: parent
            radius: card.radius
            onClicked: card.win.go("options", card.printer.name)
        }

        Rectangle {
            id: smallBadge

            x: Theme.dp(16)
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.dp(44)
            height: Theme.dp(44)
            radius: Theme.shapeMd
            color: Theme.surfaceContainer

            Icon {
                anchors.centerIn: parent
                name: card.printer.kind === "usb" ? "usb" : "lan"
                color: Theme.subtext
            }

        }

        Column {
            anchors.left: smallBadge.right
            anchors.leftMargin: Theme.dp(14)
            anchors.right: smallChip.left
            anchors.rightMargin: Theme.dp(12)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.dp(2)

            LText {
                width: parent.width
                role: "titleMedium"
                weight: 600
                elide: Text.ElideRight
                text: card.printer.info
            }

            LText {
                width: parent.width
                role: "bodyMedium"
                color: Theme.subtext
                elide: Text.ElideRight
                text: card.where(card.printer)
            }

        }

        StatusChip {
            id: smallChip

            anchors.right: parent.right
            anchors.rightMargin: Theme.dp(16)
            anchors.verticalCenter: parent.verticalCenter
            status: card.status
        }

    }

}
