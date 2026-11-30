import QtQuick
import qs
import qs.lucidclock
import qs.lucidui

// scanning, through sane: the page as it came out on the left, how to scan it
// and the big Scan button on the right, and the pages so far under the picture
// to save as one pdf or as pictures. under the window's width, one column
Item {
    id: page

    required property var app
    required property var win
    property bool shown: false
    // null until asked; [] when sane found none
    property var scanners: null
    property string trouble: ""
    property int which: 0
    property string mode: "Color"
    property int resolution: 300
    property string size: "letter"
    property string format: "pdf"
    property bool scanning: false
    property real progress: 0
    // the scanned pages: temporary pngs until saved
    property var pages: []
    property int showing: -1
    readonly property var scanner: page.scanners && page.scanners.length > page.which ? page.scanners[page.which] : null
    readonly property bool wide: page.width >= Theme.dp(860)
    readonly property var sizes: {
        const w = page.scanner ? page.scanner.maxW : 216, h = page.scanner ? page.scanner.maxH : 297;
        return {
            "letter": [Math.min(w, 215.9), Math.min(h, 279.4)],
            "a4": [Math.min(w, 210), Math.min(h, 297)],
            "full": [w, h]
        };
    }

    function look() {
        page.scanners = null;
        page.trouble = "";
        page.app.call("scanners", {}, (m) => {
            if (m.ok === false) {
                page.trouble = String(m.detail).indexOf("nosane") >= 0 ? "nosane" : "other";
                page.scanners = [];
                return ;
            }
            page.scanners = m.scanners;
            page.which = 0;
            const s = page.scanner;
            if (s && s.resolutions.indexOf(page.resolution) < 0)
                page.resolution = s.resolutions.indexOf(300) >= 0 ? 300 : s.resolutions[0];

        });
    }

    function scan() {
        if (!page.scanner || page.scanning)
            return ;

        page.scanning = true;
        page.progress = 0;
        const dims = page.sizes[page.size];
        page.app.call("scan", {
            "device": page.scanner.id,
            "mode": page.mode,
            "resolution": page.resolution,
            "width": dims[0],
            "height": dims[1]
        }, (m) => {
            page.scanning = false;
            if (m.ok === false) {
                if (String(m.detail).indexOf("cancelled") < 0)
                    page.win.toast(I18n.tr("The scan did not work: %1").arg(String(m.detail).replace(/^scan:/, "")));

                return ;
            }
            page.pages = page.pages.concat([m.path]);
            page.showing = page.pages.length - 1;
        });
    }

    function drop(i) {
        page.app.call("scanDrop", {
            "path": page.pages[i]
        });
        page.pages = page.pages.filter((p, k) => {
            return k !== i;
        });
        page.showing = Math.min(page.showing, page.pages.length - 1);
    }

    function save() {
        page.app.call("scanSave", {
            "pages": page.pages,
            "format": page.format,
            "resolution": page.resolution,
            "name": nameField.text.trim(),
            "folder": I18n.tr("Scans")
        }, (m) => {
            if (m.ok === false) {
                page.win.toast(page.win.trouble(m));
                return ;
            }
            page.pages = [];
            page.showing = -1;
            nameField.text = "";
            page.win.toast(I18n.tr("Saved in %1").arg(m.saved[0].replace(/\/[^/]*$/, "").replace(/^.*\//, "")));
            Qt.openUrlExternally("file://" + m.saved[0].replace(/\/[^/]*$/, ""));
        });
    }

    onShownChanged: {
        if (page.shown && page.scanners === null)
            page.look();

    }

    Connections {
        function onScanProgress(t) {
            page.progress = t;
        }

        target: page.app
    }

    // ---- no sane, or no scanner
    Column {
        visible: page.scanners !== null && page.scanners.length === 0
        anchors.centerIn: parent
        width: Math.min(parent.width - Theme.dp(48), Theme.dp(460))
        spacing: Theme.dp(16)

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "document_scanner"
            size: Theme.dp(56)
            color: Theme.subtext
        }

        LText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "titleLarge"
            weight: 600
            wrapMode: Text.Wrap
            text: page.trouble === "nosane" ? I18n.tr("Scanning needs SANE") : I18n.tr("No scanner found")
        }

        LText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "bodyLarge"
            color: Theme.subtext
            wrapMode: Text.Wrap
            text: page.trouble === "nosane" ? I18n.tr("It is what lets this computer talk to scanners. Lucid installs it and asks for your password.") : I18n.tr("Check it is switched on and plugged in. Just installed SANE? Unplug the USB cable and plug it in again.")
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.dp(10)

            Button {
                visible: page.trouble === "nosane"
                variant: "filled"
                size: "m"
                icon: "download"
                text: I18n.tr("Install")
                onClicked: page.app.call("installDriver", {
                    "package": "sane"
                }, (m) => {
                    if (m.ok === false)
                        page.win.toast(page.win.trouble(m));
                    else
                        page.look();
                })
            }

            Button {
                visible: page.trouble !== "nosane"
                variant: "filled"
                size: "m"
                icon: "refresh"
                text: I18n.tr("Look again")
                onClicked: page.look()
            }

        }

    }

    LoadingIndicator {
        visible: page.scanners === null
        anchors.centerIn: parent
        width: Theme.dp(56)
        height: Theme.dp(56)
    }

    // ---- scanning
    Scroller {
        id: scroller

        visible: page.scanner !== null
        anchors.fill: parent
        contentHeight: body.implicitHeight + Theme.dp(40)

        Item {
            id: body

            readonly property real pad: Theme.dp(20)
            readonly property real sideW: page.wide ? Theme.dp(360) : body.width

            x: body.pad
            y: body.pad
            width: scroller.width - body.pad * 2
            implicitHeight: page.wide ? Math.max(left.implicitHeight, side.implicitHeight) : side.implicitHeight + Theme.dp(16) + left.implicitHeight

            // ---- the page as scanned, and the pages so far
            Column {
                id: left

                y: page.wide ? 0 : side.implicitHeight + Theme.dp(16)
                width: page.wide ? body.width - body.sideW - Theme.dp(20) : body.width
                spacing: Theme.dp(12)

                Rectangle {
                    id: sheet

                    readonly property var dims: page.sizes[page.size]

                    anchors.horizontalCenter: parent.horizontalCenter
                    height: Math.min(Theme.dp(520), width * dims[1] / dims[0])
                    width: Math.min(parent.width, Theme.dp(520) * dims[0] / dims[1])
                    radius: Theme.shapeMd
                    color: Theme.surfaceContainer
                    clip: true

                    Image {
                        anchors.fill: parent
                        visible: page.showing >= 0
                        source: page.showing >= 0 ? "file://" + page.pages[page.showing] : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        smooth: true
                    }

                    Column {
                        visible: page.showing < 0 && !page.scanning
                        anchors.centerIn: parent
                        width: parent.width - Theme.dp(48)
                        spacing: Theme.dp(10)

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "document_scanner"
                            size: Theme.dp(44)
                            color: Theme.subtext
                        }

                        LText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            role: "bodyLarge"
                            color: Theme.subtext
                            wrapMode: Text.Wrap
                            text: I18n.tr("Lay the page face down on the glass, against the corner with the mark, and close the lid.")
                        }

                    }

                    // the scan coming in, top to bottom
                    Rectangle {
                        visible: page.scanning
                        width: parent.width
                        height: parent.height * page.progress
                        color: Theme.alpha(Theme.primary, 0.14)

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Theme.dp(3)
                            color: Theme.primary
                        }

                    }

                }

                // the pages so far
                Flow {
                    visible: page.pages.length > 0
                    width: parent.width
                    spacing: Theme.dp(10)

                    Repeater {
                        model: page.pages

                        delegate: Rectangle {
                            id: thumb

                            required property string modelData
                            required property int index

                            width: Theme.dp(72)
                            height: Theme.dp(92)
                            radius: Theme.shapeSm
                            color: Theme.surfaceContainer
                            border.width: page.showing === index ? 2 : 0
                            border.color: Theme.primary

                            Image {
                                anchors.fill: parent
                                anchors.margins: Theme.dp(4)
                                source: "file://" + thumb.modelData
                                sourceSize.width: 140
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: false
                            }

                            StateLayer {
                                anchors.fill: parent
                                radius: thumb.radius
                                onClicked: page.showing = thumb.index
                            }

                            IconButton {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: -Theme.dp(6)
                                size: "xs"
                                variant: "tonal"
                                icon: "close"
                                tooltip: I18n.tr("Leave this page out")
                                onClicked: page.drop(thumb.index)
                            }

                        }

                    }

                }

            }

            // ---- how to scan, and the button
            Column {
                id: side

                x: page.wide ? body.width - body.sideW : 0
                width: body.sideW
                spacing: Theme.dp(12)

                Rectangle {
                    width: parent.width
                    implicitHeight: how.implicitHeight + Theme.dp(40)
                    radius: Theme.shapeXl
                    color: Theme.surfaceContainer

                    Column {
                        id: how

                        x: Theme.dp(20)
                        y: Theme.dp(20)
                        width: parent.width - Theme.dp(40)
                        spacing: Theme.dp(14)

                        LText {
                            width: parent.width
                            role: "titleMedium"
                            weight: 600
                            elide: Text.ElideRight
                            text: page.scanner ? page.scanner.name : ""
                        }

                        LText {
                            role: "labelLarge"
                            color: Theme.subtext
                            text: I18n.tr("Colour")
                        }

                        ButtonGroup {
                            options: [{
                                "key": "Color",
                                "label": I18n.tr("In colour")
                            }, {
                                "key": "Gray",
                                "label": I18n.tr("Grey")
                            }, {
                                "key": "Lineart",
                                "label": I18n.tr("Black and white")
                            }].filter((o) => {
                                return !page.scanner || page.scanner.modes.indexOf(o.key) >= 0;
                            })
                            current: page.mode
                            equalWidth: false
                            onPicked: (key) => {
                                return page.mode = key;
                            }
                        }

                        LText {
                            role: "labelLarge"
                            color: Theme.subtext
                            text: I18n.tr("Detail")
                        }

                        ButtonGroup {
                            options: [{
                                "key": 150,
                                "label": I18n.tr("Document")
                            }, {
                                "key": 300,
                                "label": I18n.tr("Normal")
                            }, {
                                "key": 600,
                                "label": I18n.tr("Photo")
                            }].filter((o) => {
                                return !page.scanner || page.scanner.resolutions.indexOf(o.key) >= 0;
                            })
                            current: page.resolution
                            equalWidth: false
                            onPicked: (key) => {
                                return page.resolution = key;
                            }
                        }

                        LText {
                            role: "bodyMedium"
                            color: Theme.subtext
                            text: I18n.tr("%1 dots per inch").arg(page.resolution)
                        }

                        LText {
                            role: "labelLarge"
                            color: Theme.subtext
                            text: I18n.tr("Size")
                        }

                        ButtonGroup {
                            options: [{
                                "key": "letter",
                                "label": I18n.tr("Letter")
                            }, {
                                "key": "a4",
                                "label": "A4" // i18n-skip
                            }, {
                                "key": "full",
                                "label": I18n.tr("All the glass")
                            }]
                            current: page.size
                            equalWidth: false
                            onPicked: (key) => {
                                return page.size = key;
                            }
                        }

                    }

                }

                // the one thing this page is for
                Button {
                    width: parent.width
                    variant: page.scanning ? "tonal" : "filled"
                    size: "m"
                    icon: page.scanning ? "close" : "document_scanner"
                    text: page.scanning ? I18n.tr("Stop scanning (%1%)").arg(Math.round(page.progress * 100)) : (page.pages.length > 0 ? I18n.tr("Scan another page") : I18n.trc("scanner", "Scan"))
                    onClicked: page.scanning ? page.app.call("scanCancel", {}) : page.scan()
                }

                // ---- keeping what was scanned
                Rectangle {
                    visible: page.pages.length > 0
                    width: parent.width
                    implicitHeight: keep.implicitHeight + Theme.dp(40)
                    radius: Theme.shapeXl
                    color: Theme.surfaceContainer

                    Column {
                        id: keep

                        x: Theme.dp(20)
                        y: Theme.dp(20)
                        width: parent.width - Theme.dp(40)
                        spacing: Theme.dp(12)

                        LText {
                            role: "titleMedium"
                            weight: 600
                            text: I18n.trn("%1 page", "%1 pages", page.pages.length)
                        }

                        TextField {
                            id: nameField

                            width: parent.width
                            label: I18n.tr("Name")
                            placeholder: I18n.tr("Today's date and time")
                            onAccepted: page.save()
                        }

                        ButtonGroup {
                            options: [{
                                "key": "pdf",
                                "label": page.pages.length > 1 ? I18n.tr("PDF, one file") : "PDF" // i18n-skip
                            }, {
                                "key": "jpeg",
                                "label": "JPG" // i18n-skip
                            }, {
                                "key": "png",
                                "label": "PNG" // i18n-skip
                            }]
                            current: page.format
                            equalWidth: false
                            onPicked: (key) => {
                                return page.format = key;
                            }
                        }

                        Button {
                            width: parent.width
                            variant: "filled"
                            size: "m"
                            icon: "save"
                            disabled: page.scanning
                            text: I18n.tr("Save in Documents")
                            onClicked: page.save()
                        }

                    }

                }

            }

        }

    }

}
