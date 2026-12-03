import QtQuick
import qs
import qs.lucidclock
import qs.lucidui

// adding a printer: what cups finds by USB and on the network, each with the
// one step it still needs (none, its driver, a driver to install), and an
// address to type when it does not show up
Item {
    id: page

    required property var app
    required property var win
    property bool shown: false
    property bool searching: false
    property var devices: []
    // the uri being added or having its driver installed
    property string busy: ""

    function search() {
        page.searching = true;
        page.app.call("devices", {}, (m) => {
            page.searching = false;
            page.devices = m.ok ? m.devices : [];
            if (m.ok === false)
                page.win.toast(page.win.trouble(m));

        });
    }

    function added(m) {
        page.busy = "";
        if (m.ok === false) {
            page.win.toast(page.win.trouble(m));
            return ;
        }
        const p = page.app.printer(m.printer);
        page.win.toast(I18n.tr("%1 is ready to print").arg(p ? p.info : m.printer));
        page.devices = page.devices.filter((d) => {
            return d.uri !== addressField.text;
        });
        page.win.go("home");
    }

    function add(d) {
        page.busy = d.uri;
        page.app.call("add", {
            "uri": d.uri,
            "driver": d.driverless ? "everywhere" : d.drivers[0].ppd,
            "info": d.name,
            "deviceId": d.deviceId
        }, page.added);
    }

    // shortcut: always offers gutenprint, which covers canon and epson and
    // many more; hp (hplip) and brother would need their own package here
    function installThenAdd(d) {
        page.busy = d.uri;
        page.app.call("installDriver", {
            "package": "gutenprint"
        }, (m) => {
            if (m.ok === false) {
                page.busy = "";
                page.win.toast(page.win.trouble(m));
                return ;
            }
            page.app.call("drivers", {
                "deviceId": d.deviceId,
                "model": d.name
            }, (r) => {
                if (r.ok && r.drivers.length > 0) {
                    page.add(Object.assign({}, d, {
                        "drivers": r.drivers
                    }));
                } else {
                    page.busy = "";
                    page.win.toast(I18n.tr("Gutenprint has no driver for this printer"));
                }
            });
        });
    }

    onShownChanged: {
        if (page.shown)
            page.search();

    }

    Scroller {
        id: scroller

        anchors.fill: parent
        contentHeight: col.implicitHeight + Theme.dp(56)

        Column {
            id: col

            x: (scroller.width - width) / 2
            y: Theme.dp(28)
            width: Math.min(scroller.width - Theme.dp(40), Theme.dp(680))
            spacing: Theme.dp(16)

            LText {
                width: parent.width
                role: "bodyLarge"
                color: Theme.subtext
                wrapMode: Text.Wrap
                text: I18n.tr("Plug the printer in by USB or switch it on in your network. It shows up here by itself.")
            }

            Repeater {
                model: page.devices

                delegate: Rectangle {
                    id: dev

                    required property var modelData
                    readonly property bool needsDriver: !modelData.driverless && modelData.drivers.length === 0
                    readonly property bool working: page.busy === modelData.uri

                    width: col.width
                    implicitHeight: devCol.implicitHeight + Theme.dp(44)
                    radius: Theme.shapeXl
                    color: Theme.surfaceContainer

                    Column {
                        id: devCol

                        x: Theme.dp(22)
                        y: Theme.dp(22)
                        width: dev.width - Theme.dp(44)
                        spacing: Theme.dp(18)

                        Item {
                            width: parent.width
                            height: Theme.dp(56)

                            Rectangle {
                                id: devBadge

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
                                anchors.left: devBadge.right
                                anchors.leftMargin: Theme.dp(14)
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.dp(2)

                                LText {
                                    width: parent.width
                                    role: "titleLarge"
                                    weight: 600
                                    elide: Text.ElideRight
                                    text: dev.modelData.name
                                }

                                Row {
                                    spacing: Theme.dp(6)

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: dev.modelData.kind === "usb" ? "usb" : "lan"
                                        size: Theme.dp(16)
                                        color: Theme.subtext
                                    }

                                    LText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "bodyMedium"
                                        color: Theme.subtext
                                        text: dev.modelData.kind === "usb" ? I18n.tr("Found by USB") : I18n.tr("Found on your network")
                                    }

                                }

                            }

                        }

                        // what it still needs, said plainly
                        Rectangle {
                            width: parent.width
                            height: needText.implicitHeight + Theme.dp(32)
                            radius: Theme.shapeLg
                            color: Theme.surfaceHigh

                            Icon {
                                id: needIcon

                                x: Theme.dp(16)
                                y: Theme.dp(16)
                                name: dev.needsDriver ? "download" : "check_circle"
                                color: dev.needsDriver ? Theme.warning : Theme.fgPrimaryContainer
                            }

                            Column {
                                id: needText

                                anchors.left: needIcon.right
                                anchors.leftMargin: Theme.dp(12)
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.dp(16)
                                y: Theme.dp(16)
                                spacing: Theme.dp(4)

                                LText {
                                    width: parent.width
                                    role: "titleMedium"
                                    weight: 600
                                    wrapMode: Text.Wrap
                                    text: dev.needsDriver ? I18n.tr("It needs its driver") : (dev.modelData.driverless ? I18n.tr("Ready to add, no driver needed") : I18n.tr("Its driver is already here"))
                                }

                                LText {
                                    width: parent.width
                                    role: "bodyLarge"
                                    color: Theme.subtext
                                    wrapMode: Text.Wrap
                                    text: dev.needsDriver ? I18n.tr("The driver turns what you print into this printer's own language. Lucid installs the right one (Gutenprint); it asks for your password to do it.") : (dev.modelData.driverless ? I18n.tr("It speaks the common printing language, so it works as it is.") : dev.modelData.drivers[0].label)
                                }

                            }

                        }

                        Row {
                            spacing: Theme.dp(10)

                            Button {
                                variant: "filled"
                                size: "m"
                                disabled: page.busy !== ""
                                icon: dev.needsDriver ? "download" : "add"
                                text: dev.working ? I18n.tr("Adding…") : (dev.needsDriver ? I18n.tr("Install and add") : I18n.tr("Add"))
                                onClicked: dev.needsDriver ? page.installThenAdd(dev.modelData) : page.add(dev.modelData)
                            }

                            LoadingIndicator {
                                visible: dev.working
                                anchors.verticalCenter: parent.verticalCenter
                                width: Theme.dp(36)
                                height: Theme.dp(36)
                            }

                        }

                    }

                }

            }

            // still looking, or found nothing
            Rectangle {
                width: col.width
                height: Theme.dp(80)
                radius: Theme.shapeXl
                color: Theme.surfaceLow

                Rectangle {
                    id: lookBadge

                    x: Theme.dp(18)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.dp(44)
                    height: Theme.dp(44)
                    radius: Theme.shapeMd
                    color: Theme.surfaceContainer

                    Icon {
                        anchors.centerIn: parent
                        name: "search"
                        color: Theme.fgPrimaryContainer
                    }

                }

                Column {
                    anchors.left: lookBadge.right
                    anchors.leftMargin: Theme.dp(14)
                    anchors.right: lookAction.left
                    anchors.rightMargin: Theme.dp(12)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.dp(2)

                    LText {
                        width: parent.width
                        role: "titleMedium"
                        weight: 600
                        elide: Text.ElideRight
                        text: page.searching ? I18n.tr("Looking for printers…") : (page.devices.length === 0 ? I18n.tr("No new printers found") : I18n.tr("That is all for now"))
                    }

                    LText {
                        width: parent.width
                        role: "bodyMedium"
                        color: Theme.subtext
                        elide: Text.ElideRight
                        text: I18n.tr("By USB and on your network, for a few seconds")
                    }

                }

                Item {
                    id: lookAction

                    anchors.right: parent.right
                    anchors.rightMargin: Theme.dp(18)
                    anchors.verticalCenter: parent.verticalCenter
                    width: page.searching ? Theme.dp(36) : again.width
                    height: Theme.dp(36)

                    LoadingIndicator {
                        visible: page.searching
                        anchors.fill: parent
                    }

                    Button {
                        id: again

                        visible: !page.searching
                        variant: "tonal"
                        icon: "refresh"
                        text: I18n.tr("Look again")
                        onClicked: page.search()
                    }

                }

            }

            // by address, for one that does not announce itself
            Rectangle {
                width: col.width
                implicitHeight: addrCol.implicitHeight + Theme.dp(40)
                radius: Theme.shapeXl
                color: Theme.surfaceLow

                Column {
                    id: addrCol

                    x: Theme.dp(20)
                    y: Theme.dp(20)
                    width: parent.width - Theme.dp(40)
                    spacing: Theme.dp(12)

                    LText {
                        role: "titleMedium"
                        weight: 600
                        text: I18n.tr("Not showing up? Add it by its address")
                    }

                    Item {
                        width: parent.width
                        height: addressField.height

                        TextField {
                            id: addressField

                            anchors.left: parent.left
                            anchors.right: byAddress.left
                            anchors.rightMargin: Theme.dp(10)
                            label: I18n.tr("Address")
                            placeholder: "ipp://192.168.1.20/ipp/print" // i18n-skip
                            onAccepted: byAddress.clicked()
                        }

                        Button {
                            id: byAddress

                            anchors.right: parent.right
                            anchors.verticalCenter: addressField.verticalCenter
                            variant: "outlined"
                            size: "m"
                            icon: "link"
                            text: I18n.tr("Add")
                            disabled: !/^[a-z]+:\/\/\S+$/.test(addressField.text.trim()) || page.busy !== ""
                            onClicked: {
                                const uri = addressField.text.trim();
                                page.busy = uri;
                                page.app.call("add", {
                                    "uri": uri,
                                    "driver": "everywhere",
                                    "info": uri.replace(/^[a-z]+:\/\//, "").split(/[/:]/)[0]
                                }, page.added);
                            }
                        }

                    }

                    LText {
                        width: parent.width
                        role: "bodyMedium"
                        color: Theme.subtext
                        wrapMode: Text.Wrap
                        text: I18n.tr("Works with printers that speak IPP, which is nearly every one made in the last ten years.")
                    }

                }

            }

        }

    }

}
