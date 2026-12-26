import QtQuick
import qs
import qs.lucidclock
import qs.lucidui

// your printers, the one used first in front, and the queue beside them (under
// them when the window is narrow)
Item {
    id: page

    required property var app
    required property var win
    readonly property bool wide: page.width >= Theme.dp(860)
    readonly property bool several: page.app.printers.length > 1
    // cups or what lucid reads it with is not installed: offered from here
    readonly property bool missing: page.app.trouble === "missing"
    // installing it or switching it on, behind the password dialog
    property bool working: false

    // ---- cups away, or nothing to show yet
    Column {
        visible: page.app.heard && (page.app.trouble !== "" || page.app.printers.length === 0)
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.dp(48), Theme.dp(440))
        spacing: Theme.dp(16)

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: page.app.trouble !== "" && !page.missing ? "power_settings_new" : "print"
            size: Theme.dp(56)
            color: Theme.subtext
        }

        LText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "titleLarge"
            weight: 600
            wrapMode: Text.Wrap
            text: page.missing ? I18n.tr("Printing needs CUPS") : (page.app.trouble !== "" ? I18n.tr("Printing is switched off") : I18n.tr("No printers yet"))
        }

        LText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "bodyLarge"
            color: Theme.subtext
            wrapMode: Text.Wrap
            text: page.missing ? I18n.tr("It is what lets this computer talk to printers. Lucid installs it and asks for your password.") : (page.app.trouble !== "" ? I18n.tr("The print service (CUPS) is not running on this computer.") : I18n.tr("Plug one in by USB or switch it on in your network, and add it here."))
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.dp(10)

            Button {
                variant: "filled"
                size: "m"
                disabled: page.working
                icon: page.missing ? "download" : (page.app.trouble !== "" ? "power_settings_new" : "add")
                text: page.missing ? I18n.tr("Install") : (page.app.trouble !== "" ? I18n.tr("Switch it on") : I18n.tr("Add a printer"))
                onClicked: {
                    if (page.app.trouble === "") {
                        page.win.go("add");
                        return ;
                    }
                    // both ask for the password; installing takes a while
                    page.working = true;
                    const done = (m) => {
                        page.working = false;
                        if (m.ok === false)
                            page.win.toast(String(m.detail || "").indexOf("install:") === 0 ? I18n.tr("CUPS could not be installed") : page.win.trouble(m));

                    };
                    if (page.missing)
                        page.app.call("installDriver", {
                            "package": "cups"
                        }, done);
                    else
                        page.app.call("startCups", {}, done);
                }
            }

            LoadingIndicator {
                visible: page.working
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.dp(36)
                height: Theme.dp(36)
            }

        }

    }

    Scroller {
        id: scroller

        visible: page.app.trouble === "" && page.app.printers.length > 0
        anchors.fill: parent
        contentHeight: body.implicitHeight + Theme.dp(40)

        Item {
            id: body

            readonly property real pad: Theme.dp(20)

            x: body.pad
            y: body.pad
            width: scroller.width - body.pad * 2
            implicitHeight: page.wide ? Math.max(printersCol.implicitHeight, queue.implicitHeight) : printersCol.implicitHeight + Theme.dp(20) + queue.implicitHeight

            Column {
                id: printersCol

                width: page.wide ? body.width - queue.width - Theme.dp(20) : body.width
                spacing: Theme.dp(12)

                Repeater {
                    model: page.app.printers

                    delegate: PrinterCard {
                        required property var modelData
                        required property int index

                        printer: modelData
                        app: page.app
                        win: page.win
                        big: index === 0
                    }

                }

            }

            // ---- the queue
            Rectangle {
                id: queue

                x: page.wide ? body.width - width : 0
                y: page.wide ? 0 : printersCol.implicitHeight + Theme.dp(20)
                width: page.wide ? Theme.dp(360) : body.width
                implicitHeight: queueCol.implicitHeight + Theme.dp(40)
                height: page.wide ? Math.max(implicitHeight, printersCol.implicitHeight) : implicitHeight
                radius: Theme.shapeXl
                color: Theme.surfaceContainer

                Column {
                    id: queueCol

                    x: Theme.dp(20)
                    y: Theme.dp(20)
                    width: queue.width - Theme.dp(40)
                    spacing: Theme.dp(12)

                    Item {
                        width: parent.width
                        height: Theme.dp(28)

                        LText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "titleMedium"
                            weight: 600
                            text: I18n.tr("In the queue")
                        }

                        LText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodyMedium"
                            color: Theme.subtext
                            visible: page.app.jobs.length > 0
                            text: I18n.trn("%1 job", "%1 jobs", page.app.jobs.length)
                        }

                    }

                    LText {
                        visible: page.app.jobs.length === 0
                        width: parent.width
                        role: "bodyLarge"
                        color: Theme.subtext
                        wrapMode: Text.Wrap
                        text: I18n.tr("Nothing waiting. What you print shows up here, and you can pause or cancel it.")
                    }

                    Repeater {
                        model: page.app.jobs

                        delegate: JobCard {
                            required property var modelData

                            job: modelData
                            app: page.app
                            win: page.win
                            printerLabel: {
                                if (!page.several)
                                    return "";

                                const p = page.app.printer(modelData.printer);
                                return p ? p.info : modelData.printer;
                            }
                        }

                    }

                    // ---- what already printed
                    LText {
                        visible: page.app.done.length > 0
                        topPadding: Theme.dp(8)
                        role: "titleMedium"
                        weight: 600
                        text: I18n.tr("Printed lately")
                    }

                    Repeater {
                        model: page.app.done.slice(0, 6)

                        delegate: Item {
                            required property var modelData

                            width: queueCol.width
                            height: Math.max(Theme.dp(48), doneText.implicitHeight + Theme.dp(8))

                            Icon {
                                id: doneIcon

                                anchors.verticalCenter: parent.verticalCenter
                                name: modelData.state === "done" ? "check_circle" : "close"
                                color: modelData.state === "done" ? Theme.subtext : Theme.error
                            }

                            Column {
                                id: doneText

                                anchors.left: doneIcon.right
                                anchors.leftMargin: Theme.dp(12)
                                anchors.right: again.left
                                anchors.rightMargin: Theme.dp(8)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.dp(1)

                                LText {
                                    width: parent.width
                                    role: "bodyLarge"
                                    elide: Text.ElideRight
                                    text: modelData.title || I18n.tr("Untitled")
                                }

                                LText {
                                    width: parent.width
                                    role: "bodyMedium"
                                    color: Theme.subtext
                                    elide: Text.ElideRight
                                    text: {
                                        const when = new Date(modelData.at * 1000).toLocaleString(I18n.locale, I18n.locale.dateTimeFormat(Locale.ShortFormat));
                                        return modelData.state === "done" ? when : I18n.tr("Cancelled · %1").arg(when);
                                    }
                                }

                            }

                            Button {
                                id: again

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                visible: modelData.kept
                                variant: "text"
                                size: "s"
                                icon: "replay"
                                text: I18n.tr("Print again")
                                onClicked: page.app.call("reprint", {
                                    "job": modelData.id
                                }, (m) => {
                                    page.win.toast(m.ok ? I18n.tr("Printing it again") : page.win.trouble(m));
                                })
                            }

                        }

                    }

                    Divider {
                        width: parent.width
                    }

                    // a day of copies kept, so anything printed can be printed again
                    Item {
                        width: parent.width
                        height: Math.max(Theme.dp(48), keepText.implicitHeight)

                        Column {
                            id: keepText

                            anchors.left: parent.left
                            anchors.right: keepSwitch.left
                            anchors.rightMargin: Theme.dp(12)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.dp(2)

                            LText {
                                width: parent.width
                                role: "bodyLarge"
                                wrapMode: Text.Wrap
                                text: I18n.tr("Let me print things again")
                            }

                            LText {
                                width: parent.width
                                role: "bodyMedium"
                                color: Theme.subtext
                                wrapMode: Text.Wrap
                                text: I18n.tr("Keeps a copy of what you print for a day")
                            }

                        }

                        Switch {
                            id: keepSwitch

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            checked: page.app.keepJobs
                            onToggled: (v) => {
                                page.app.call("keepJobs", {
                                    "keep": v
                                }, (m) => {
                                    if (m.ok === false)
                                        page.win.toast(page.win.trouble(m));

                                });
                            }
                        }

                    }

                    // notices with the window closed: the app starts with the session
                    Item {
                        width: parent.width
                        height: Math.max(Theme.dp(48), watchText.implicitHeight)

                        Column {
                            id: watchText

                            anchors.left: parent.left
                            anchors.right: watchSwitch.left
                            anchors.rightMargin: Theme.dp(12)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.dp(2)

                            LText {
                                width: parent.width
                                role: "bodyLarge"
                                wrapMode: Text.Wrap
                                text: I18n.tr("Tell me when a printer stops")
                            }

                            LText {
                                width: parent.width
                                role: "bodyMedium"
                                color: Theme.subtext
                                wrapMode: Text.Wrap
                                text: I18n.tr("Even with this window closed, from when you log in")
                            }

                        }

                        Switch {
                            id: watchSwitch

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            checked: page.app.watching
                            onToggled: (v) => {
                                page.app.call("background", {
                                    "on": v
                                });
                            }
                        }

                    }

                }

            }

        }

    }

}
