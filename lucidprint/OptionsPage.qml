import QtQuick
import qs
import qs.lucidclock
import qs.lucidlumen
import qs.lucidui

// one printer's options. name and removing it ask for the admin password; the
// rest is yours alone (lpoptions) and changes at once, no password
Item {
    id: page

    required property var app
    required property var win
    property var printer: null
    property bool shown: false
    // removing takes a second press, while this is on
    property bool confirmRemove: false
    readonly property var p: page.printer || ({
        "name": "",
        "info": "",
        "uri": "",
        "model": "",
        "isDefault": false,
        "media": "",
        "mediaSupported": [],
        "customMin": null,
        "customMax": null,
        "color": "",
        "colorSupported": [],
        "quality": "",
        "qualitySupported": [],
        "sides": "one-sided",
        "sidesSupported": []
    })
    readonly property var papers: [{
        "key": "na_letter_8.5x11in",
        "label": I18n.tr("Letter")
    }, {
        "key": "na_oficio_8.5x13.4in",
        "label": I18n.tr("Oficio")
    }, {
        "key": "na_legal_8.5x14in",
        "label": I18n.tr("Legal")
    }, {
        "key": "iso_a4_210x297mm",
        "label": "A4" // i18n-skip
    }].filter((o) => {
        return page.p.mediaSupported.indexOf(o.key) >= 0;
    }).concat(page.p.customMax ? [{
        "key": "custom",
        "label": I18n.tr("Custom")
    }] : [])
    // a custom size in use: [w, h] in mm, else null
    readonly property var customNow: {
        const m = /^(?:Custom\.|custom_)([\d.]+)x([\d.]+)mm/i.exec(page.p.media || "");
        return m ? [parseFloat(m[1]), parseFloat(m[2])] : null;
    }
    property bool customOpen: false
    // the other connections and drivers on offer, once asked for
    property var connections: null
    property var drivers: null
    readonly property string paperNow: page.customNow || page.customOpen ? "custom" : page.p.media

    function set(key, value) {
        page.app.call("option", {
            "printer": page.p.name,
            "key": key,
            "value": value
        }, (m) => {
            if (m.ok === false)
                page.win.toast(page.win.trouble(m));

        });
    }

    // an extra the driver offers ("paperType", "inkSet", "fit"), or null
    function extra(key) {
        return page.p.extras ? page.p.extras[key] || null : null;
    }

    // what to call a driver's choice: the common ones in the window's words
    function choiceLabel(key, c) {
        const words = {
            "Both": I18n.tr("Both"),
            "Black": I18n.tr("Black only"),
            "Color": I18n.tr("Colour only"),
            "Shrink": I18n.tr("Shrink to fit"),
            "Crop": I18n.tr("Real size, trimmed"),
            "Expand": I18n.tr("Fill the page"),
            "auto": I18n.tr("Automatic"),
            "fit": I18n.tr("Shrink to fit"),
            "fill": I18n.tr("Fill the page"),
            "none": I18n.tr("Real size, trimmed"),
            "Plain": I18n.tr("Plain paper"),
            "stationery": I18n.tr("Plain paper"),
            "photographic": I18n.tr("Photo paper"),
            "Envelope": I18n.tr("Envelope")
        };
        return words[c.key] || c.label;
    }

    // asks for the admin password: the switch shows the printer's own state
    // again whatever the answer
    function admin(op, args) {
        page.app.call(op, Object.assign({
            "printer": page.p.name
        }, args), (m) => {
            if (m.ok === false)
                page.win.toast(page.win.trouble(m));

        });
    }

    function customValid() {
        const w = parseFloat(widthField.text), h = parseFloat(heightField.text);
        const lo = page.p.customMin || [0, 0], hi = page.p.customMax || [0, 0];
        return w >= lo[0] && h >= lo[1] && w <= hi[0] && h <= hi[1];
    }

    // what the fields show, from the printer, unless you are typing in them
    function fill() {
        page.connections = null;
        page.drivers = null;
        // `printer` itself: in its own change handler `p` may still be the old one
        const q = page.printer || page.p;
        page.confirmRemove = false;
        page.customOpen = /^(?:Custom\.|custom_)/i.test(q.media || "");
        if (!nameField.active)
            nameField.text = q.info;

        if (!widthField.active && !heightField.active) {
            widthField.text = page.customNow ? String(page.customNow[0]) : "";
            heightField.text = page.customNow ? String(page.customNow[1]) : "";
        }
    }

    onShownChanged: {
        if (page.shown)
            page.fill();

    }
    // the printer arrives after the page when the window opens straight on it
    onPrinterChanged: {
        if (page.shown && page.printer && nameField.text === "")
            page.fill();

    }

    Timer {
        id: confirmOff

        interval: 4000
        onTriggered: page.confirmRemove = false
    }

    Scroller {
        id: scroller

        anchors.fill: parent
        contentHeight: col.implicitHeight + Theme.dp(56)

        Column {
            id: col

            x: (scroller.width - width) / 2
            y: Theme.dp(24)
            width: Math.min(scroller.width - Theme.dp(40), Theme.dp(680))
            spacing: Theme.dp(12)

            // ---- whose it is
            Rectangle {
                width: col.width
                implicitHeight: first.implicitHeight + Theme.dp(8)
                radius: Theme.shapeXl
                color: Theme.surfaceContainer

                Column {
                    id: first

                    x: Theme.dp(20)
                    y: Theme.dp(4)
                    width: parent.width - Theme.dp(40)

                    OptionRow {
                        icon: "edit"
                        title: I18n.tr("Name")
                        subtitle: I18n.tr("Press Enter to keep it")

                        TextField {
                            id: nameField

                            width: Theme.dp(260)
                            onAccepted: {
                                const t = nameField.text.trim();
                                if (t === "" || t === page.p.info)
                                    return ;

                                page.app.call("rename", {
                                    "printer": page.p.name,
                                    "info": t
                                }, (m) => {
                                    page.win.toast(m.ok ? I18n.tr("Renamed") : page.win.trouble(m));
                                    if (m.ok === false)
                                        nameField.text = page.p.info;

                                });
                            }
                        }

                    }

                    OptionRow {
                        icon: "star"
                        title: I18n.tr("Use this one first")
                        subtitle: page.p.isDefault ? I18n.tr("Apps pick it unless you choose another") : I18n.tr("Apps pick another one now")
                        divider: false

                        Switch {
                            checked: page.p.isDefault
                            disabled: page.p.isDefault
                            onToggled: (v) => {
                                if (v)
                                    page.app.call("default", {
                                    "printer": page.p.name
                                }, (m) => {
                                    if (m.ok === false)
                                        page.win.toast(page.win.trouble(m));

                                });

                            }
                        }

                    }

                }

            }

            LText {
                leftPadding: Theme.dp(6)
                topPadding: Theme.dp(8)
                role: "titleSmall"
                weight: 600
                color: Theme.subtext
                text: I18n.tr("When you print")
            }

            // ---- how it prints
            Rectangle {
                width: col.width
                implicitHeight: second.implicitHeight + Theme.dp(8)
                radius: Theme.shapeXl
                color: Theme.surfaceContainer

                Column {
                    id: second

                    x: Theme.dp(20)
                    y: Theme.dp(4)
                    width: parent.width - Theme.dp(40)

                    OptionRow {
                        visible: page.papers.length > 0
                        icon: "description"
                        title: I18n.tr("Paper")

                        ButtonGroup {
                            options: page.papers
                            current: page.paperNow
                            equalWidth: false
                            onPicked: (key) => {
                                if (key === "custom") {
                                    page.customOpen = true;
                                    return ;
                                }
                                page.customOpen = false;
                                page.set("media", key);
                            }
                        }

                    }

                    OptionRow {
                        visible: page.customOpen
                        icon: "straighten"
                        title: I18n.tr("Custom size")
                        subtitle: page.p.customMax ? I18n.tr("Up to %1 × %2 mm").arg(Math.floor(page.p.customMax[0])).arg(Math.floor(page.p.customMax[1])) : ""

                        Row {
                            spacing: Theme.dp(8)

                            TextField {
                                id: widthField

                                width: Theme.dp(110)
                                label: I18n.tr("Width (mm)")
                                error: widthField.text !== "" && !page.customValid()
                                input.inputMethodHints: Qt.ImhFormattedNumbersOnly
                                onAccepted: keepSize.clicked()
                            }

                            TextField {
                                id: heightField

                                width: Theme.dp(110)
                                label: I18n.tr("Height (mm)")
                                error: heightField.text !== "" && !page.customValid()
                                input.inputMethodHints: Qt.ImhFormattedNumbersOnly
                                onAccepted: keepSize.clicked()
                            }

                            Button {
                                id: keepSize

                                anchors.verticalCenter: parent.verticalCenter
                                variant: "tonal"
                                icon: "check"
                                text: I18n.tr("Use")
                                disabled: !page.customValid()
                                onClicked: {
                                    const w = parseFloat(widthField.text), h = parseFloat(heightField.text);
                                    page.set("media", "Custom." + w + "x" + h + "mm");
                                    page.win.toast(I18n.tr("Paper set to %1 × %2 mm").arg(w).arg(h));
                                }
                            }

                        }

                    }

                    OptionRow {
                        visible: page.p.colorSupported.indexOf("color") >= 0 && page.p.colorSupported.indexOf("monochrome") >= 0
                        icon: "palette"
                        title: I18n.tr("Colour")

                        ButtonGroup {
                            options: [{
                                "key": "color",
                                "label": I18n.tr("In colour")
                            }, {
                                "key": "monochrome",
                                "label": I18n.tr("Black and white")
                            }]
                            current: page.p.color || "color"
                            equalWidth: false
                            onPicked: (key) => {
                                return page.set("print-color-mode", key);
                            }
                        }

                    }

                    OptionRow {
                        visible: page.p.qualitySupported.length > 1
                        icon: "tune"
                        title: I18n.tr("Quality")
                        subtitle: I18n.tr("Better quality uses more ink and takes longer")

                        ButtonGroup {
                            options: [{
                                "key": "3",
                                "label": I18n.tr("Draft")
                            }, {
                                "key": "4",
                                "label": I18n.tr("Normal")
                            }, {
                                "key": "5",
                                "label": I18n.tr("Best")
                            }].filter((o) => {
                                return page.p.qualitySupported.indexOf(parseInt(o.key)) >= 0;
                            })
                            current: page.p.quality || "4"
                            equalWidth: false
                            onPicked: (key) => {
                                return page.set("print-quality", key);
                            }
                        }

                    }

                    OptionRow {
                        visible: page.extra("paperType") !== null
                        icon: "description"
                        title: I18n.tr("Kind of paper")
                        subtitle: I18n.tr("Photo paper prints better told it is photo paper")

                        Dropdown {
                            width: Theme.dp(260)
                            host: page.win.host
                            options: page.extra("paperType") ? page.extra("paperType").choices.map((c) => {
                                return {
                                    "label": page.choiceLabel("paperType", c)
                                };
                            }) : []
                            current: page.extra("paperType") ? page.extra("paperType").choices.findIndex((c) => {
                                return c.key === page.extra("paperType").current;
                            }) : -1
                            onPicked: (i) => {
                                const x = page.extra("paperType");
                                page.set(x.key, x.choices[i].key);
                            }
                        }

                    }

                    OptionRow {
                        visible: page.extra("inkSet") !== null
                        icon: "water_drop"
                        title: I18n.tr("Ink")
                        subtitle: I18n.tr("With one cartridge empty, the other can still print")

                        ButtonGroup {
                            options: page.extra("inkSet") ? page.extra("inkSet").choices.map((c) => {
                                return {
                                    "key": c.key,
                                    "label": page.choiceLabel("inkSet", c)
                                };
                            }) : []
                            current: page.extra("inkSet") ? page.extra("inkSet").current : ""
                            equalWidth: false
                            onPicked: (key) => {
                                return page.set(page.extra("inkSet").key, key);
                            }
                        }

                    }

                    OptionRow {
                        icon: "grid_view"
                        title: I18n.tr("Pages on each sheet")
                        subtitle: I18n.tr("Several pages made smaller, to save paper")

                        ButtonGroup {
                            options: ["1", "2", "4", "6", "9", "16"].map((n) => {
                                return {
                                    "key": n,
                                    "label": n
                                };
                            })
                            current: page.p.numberUp || "1"
                            onPicked: (key) => {
                                return page.set("number-up", key);
                            }
                        }

                    }

                    OptionRow {
                        visible: page.extra("fit") !== null
                        icon: "fit_screen"
                        title: I18n.tr("When it does not fit the sheet")

                        ButtonGroup {
                            options: page.extra("fit") ? page.extra("fit").choices.map((c) => {
                                return {
                                    "key": c.key,
                                    "label": page.choiceLabel("fit", c)
                                };
                            }) : []
                            current: page.extra("fit") ? page.extra("fit").current : ""
                            equalWidth: false
                            onPicked: (key) => {
                                return page.set(page.extra("fit").key, key);
                            }
                        }

                    }

                    OptionRow {
                        icon: "swap_vert"
                        title: I18n.tr("Last page first")
                        subtitle: I18n.tr("For a printer that stacks sheets face up: the pile comes out in order")

                        Switch {
                            checked: page.p.reverse === true
                            onToggled: (v) => {
                                return page.set("outputorder", v ? "reverse" : "normal");
                            }
                        }

                    }

                    OptionRow {
                        id: sidesRow

                        readonly property bool can: page.p.sidesSupported.indexOf("two-sided-long-edge") >= 0

                        icon: "content_copy"
                        title: I18n.tr("Both sides of the page")
                        subtitle: can ? "" : I18n.tr("This printer cannot do it by itself")
                        dim: !can
                        divider: false

                        Switch {
                            visible: sidesRow.can
                            checked: page.p.sides !== "one-sided"
                            onToggled: (v) => {
                                return page.set("sides", v ? "two-sided-long-edge" : "one-sided");
                            }
                        }

                    }

                }

            }

            LText {
                leftPadding: Theme.dp(6)
                topPadding: Theme.dp(8)
                role: "titleSmall"
                weight: 600
                color: Theme.subtext
                text: I18n.tr("The printer")
            }

            // ---- the printer itself: each change asks for the admin password
            Rectangle {
                width: col.width
                implicitHeight: third.implicitHeight + Theme.dp(8)
                radius: Theme.shapeXl
                color: Theme.surfaceContainer

                Column {
                    id: third

                    x: Theme.dp(20)
                    y: Theme.dp(4)
                    width: parent.width - Theme.dp(40)

                    OptionRow {
                        icon: "pause"
                        title: I18n.tr("Paused")
                        subtitle: page.p.state === "stopped" ? I18n.tr("It keeps what you send and prints it when you resume") : I18n.tr("Prints as jobs come in")

                        Switch {
                            checked: page.p.state === "stopped"
                            onToggled: (v) => {
                                return page.admin("pause", {
                                    "pause": v
                                });
                            }
                        }

                    }

                    OptionRow {
                        icon: "close"
                        title: I18n.tr("Takes new jobs")
                        subtitle: page.p.accepting ? I18n.tr("Apps can send it things to print") : I18n.tr("Apps are told it is not taking any")

                        Switch {
                            checked: page.p.accepting !== false
                            onToggled: (v) => {
                                return page.admin("accept", {
                                    "accept": v
                                });
                            }
                        }

                    }

                    OptionRow {
                        icon: "share"
                        title: I18n.tr("Shared on your network")
                        subtitle: page.p.shared === true && page.app.sharing ? I18n.tr("Phones and computers in your home can print to it, no driver needed") : I18n.tr("Only this computer prints to it")
                        divider: false

                        Switch {
                            checked: page.p.shared === true && page.app.sharing
                            onToggled: (v) => {
                                return page.admin("share", {
                                    "share": v
                                });
                            }
                        }

                    }

                }

            }

            // ---- more, folded away
            Rectangle {
                id: more

                property bool open: false

                width: col.width
                implicitHeight: moreHead.height + (more.open ? moreCol.implicitHeight + Theme.dp(8) : 0)
                radius: Theme.shapeXl
                color: Theme.surfaceLow
                clip: true

                Item {
                    id: moreHead

                    width: parent.width
                    height: Theme.dp(60)

                    StateLayer {
                        anchors.fill: parent
                        radius: more.radius
                        onClicked: more.open = !more.open
                    }

                    Icon {
                        id: moreIcon

                        x: Theme.dp(20)
                        anchors.verticalCenter: parent.verticalCenter
                        name: "more_horiz"
                        color: Theme.fgPrimaryContainer
                    }

                    LText {
                        anchors.left: moreIcon.right
                        anchors.leftMargin: Theme.dp(16)
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyLarge"
                        text: I18n.tr("More")
                    }

                    Icon {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.dp(20)
                        anchors.verticalCenter: parent.verticalCenter
                        name: more.open ? "expand_less" : "expand_more"
                        color: Theme.subtext
                    }

                }

                Column {
                    id: moreCol

                    x: Theme.dp(20)
                    y: moreHead.height
                    width: parent.width - Theme.dp(40)
                    visible: more.open

                    OptionRow {
                        icon: "link"
                        title: I18n.tr("Where it is")
                        subtitle: page.p.uri

                        Button {
                            variant: "text"
                            icon: "swap_horiz"
                            text: I18n.tr("Change")
                            onClicked: {
                                page.connections = [];
                                page.app.call("connections", {
                                    "printer": page.p.name
                                }, (m) => {
                                    page.connections = m.ok ? m.connections.filter((c) => {
                                        return !c.current;
                                    }) : [];
                                });
                            }
                        }

                    }

                    // where else it can be reached: by usb after a new port, or on the network
                    Column {
                        visible: page.connections !== null
                        width: parent.width
                        leftPadding: Theme.dp(40)
                        spacing: Theme.dp(4)

                        LText {
                            visible: page.connections !== null && page.connections.length === 0
                            role: "bodyMedium"
                            color: Theme.subtext
                            text: I18n.tr("Looking… nothing else found yet")
                        }

                        Repeater {
                            model: page.connections || []

                            delegate: Button {
                                required property var modelData

                                variant: "tonal"
                                icon: modelData.kind === "usb" ? "usb" : "lan"
                                text: modelData.kind === "usb" ? I18n.tr("By USB: %1").arg(modelData.name) : I18n.tr("On the network: %1").arg(modelData.uri)
                                onClicked: {
                                    page.connections = null;
                                    page.admin("setDevice", {
                                        "uri": modelData.uri
                                    });
                                }
                            }

                        }

                    }

                    OptionRow {
                        icon: "print"
                        title: I18n.tr("Driver")
                        subtitle: page.p.model || I18n.tr("None")

                        Button {
                            variant: "text"
                            icon: "swap_horiz"
                            text: I18n.tr("Change")
                            onClicked: {
                                page.drivers = [];
                                page.app.call("drivers", {
                                    "model": page.p.model
                                }, (m) => {
                                    const found = m.ok ? m.drivers : [];
                                    // a network printer may speak ipp everywhere: no driver at all
                                    page.drivers = (page.p.kind === "network" ? [{
                                        "ppd": "everywhere",
                                        "label": I18n.tr("No driver (IPP Everywhere)")
                                    }] : []).concat(found);
                                });
                            }
                        }

                    }

                    Column {
                        visible: page.drivers !== null
                        width: parent.width
                        leftPadding: Theme.dp(40)
                        spacing: Theme.dp(4)

                        LText {
                            visible: page.drivers !== null && page.drivers.length === 0
                            role: "bodyMedium"
                            color: Theme.subtext
                            text: I18n.tr("Looking… nothing else found yet")
                        }

                        Repeater {
                            model: page.drivers || []

                            delegate: Button {
                                required property var modelData

                                variant: "tonal"
                                icon: "print"
                                text: modelData.label
                                onClicked: {
                                    page.drivers = null;
                                    page.admin("setDriver", {
                                        "driver": modelData.ppd
                                    });
                                }
                            }

                        }

                    }

                    OptionRow {
                        icon: "help"
                        title: I18n.tr("What its lamps mean")
                        subtitle: I18n.tr("Count the flashes and see what to do")

                        Button {
                            variant: "text"
                            icon: "arrow_forward"
                            text: I18n.tr("Open")
                            onClicked: page.win.go("lamp", page.p.name)
                        }

                    }

                    OptionRow {
                        icon: "open_in_new"
                        title: I18n.tr("Everything CUPS can do")
                        subtitle: I18n.tr("Its own page in the browser, for the rarely needed settings")
                        divider: false

                        Button {
                            variant: "text"
                            icon: "open_in_new"
                            text: I18n.tr("Open")
                            onClicked: Qt.openUrlExternally("http://localhost:631/printers/" + encodeURIComponent(page.p.name))
                        }

                    }

                }

                Behavior on implicitHeight {
                    NumberAnimation {
                        duration: Theme.durMedium
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Theme.easeEmphasizedDecel
                    }

                }

            }

            Button {
                variant: page.confirmRemove ? "filled" : "text"
                danger: true
                size: "m"
                icon: "delete"
                text: page.confirmRemove ? I18n.tr("Press again to remove it") : I18n.tr("Remove this printer")
                onClicked: {
                    if (!page.confirmRemove) {
                        page.confirmRemove = true;
                        confirmOff.restart();
                        return ;
                    }
                    const info = page.p.info;
                    page.app.call("remove", {
                        "printer": page.p.name
                    }, (m) => {
                        if (m.ok === false) {
                            page.win.toast(page.win.trouble(m));
                            return ;
                        }
                        page.win.toast(I18n.tr("%1 removed").arg(info));
                        page.win.go("home");
                    });
                }
            }

        }

    }

}
