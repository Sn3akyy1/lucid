import QtQuick
import qs
import qs.lucidui

// one job in the queue: what it is, how far it has got, pause and cancel
Rectangle {
    id: card

    required property var job
    required property var app
    required property var win
    // the printer's name on it, when there is more than one to tell apart
    property string printerLabel: ""
    readonly property bool going: card.job.state === "printing"
    readonly property bool held: card.job.state === "held"

    function iconOf(title) {
        return /\.(png|jpe?g|gif|webp|heic|tiff?|bmp)$/i.test(title) ? "image" : "description";
    }

    function line(j) {
        if (j.state === "printing")
            return j.pages > 0 ? I18n.tr("Page %1 of %2").arg(Math.min(j.pages, j.done + 1)).arg(j.pages) : I18n.tr("Printing");

        if (j.state === "held")
            return I18n.tr("Paused");

        if (j.state === "stopped")
            return I18n.tr("Stopped: the printer needs you");

        return I18n.tr("Waiting its turn");
    }

    function reply(m) {
        if (m.ok === false)
            card.win.toast(card.win.trouble(m));

    }

    width: parent ? parent.width : 0
    implicitHeight: col.implicitHeight + Theme.dp(32)
    radius: Theme.shapeLg
    color: Theme.surfaceHigh

    Column {
        id: col

        x: Theme.dp(16)
        y: Theme.dp(16)
        width: card.width - Theme.dp(32)
        spacing: Theme.dp(12)

        Item {
            width: parent.width
            height: Math.max(Theme.dp(40), texts.implicitHeight)

            Icon {
                id: kind

                anchors.verticalCenter: parent.verticalCenter
                name: card.iconOf(card.job.title)
                color: card.going ? Theme.fgPrimaryContainer : Theme.subtext
            }

            Column {
                id: texts

                anchors.left: kind.right
                anchors.leftMargin: Theme.dp(12)
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(2)

                LText {
                    width: parent.width
                    role: "titleSmall"
                    weight: 600
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: card.job.title || I18n.tr("Untitled")
                }

                LText {
                    width: parent.width
                    role: "bodyMedium"
                    color: card.job.state === "stopped" ? Theme.error : Theme.subtext
                    elide: Text.ElideRight
                    text: card.printerLabel ? card.line(card.job) + " · " + card.printerLabel : card.line(card.job)
                }

            }

        }

        LinearProgress {
            visible: card.going && card.job.pages > 0
            width: parent.width
            value: card.job.pages > 0 ? card.job.done / card.job.pages : 0
            thickness: Theme.dp(6)
            wavy: true
        }

        Row {
            spacing: Theme.dp(8)

            Button {
                variant: "tonal"
                size: "s"
                icon: card.held ? "play_arrow" : "pause"
                text: card.held ? I18n.trc("print job", "Resume") : I18n.trc("print job", "Pause")
                onClicked: card.app.call("hold", {
                    "job": card.job.id,
                    "hold": !card.held
                }, card.reply)
            }

            Button {
                variant: "text"
                size: "s"
                danger: true
                icon: "close"
                text: I18n.tr("Cancel")
                onClicked: card.app.call("cancel", {
                    "job": card.job.id
                }, card.reply)
            }

        }

    }

}
