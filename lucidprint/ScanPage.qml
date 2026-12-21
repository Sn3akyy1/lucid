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
    // cropping the page shown: the box, as fractions of the page
    property bool cropping: false
    property real cx: 0.05
    property real cy: 0.05
    property real cw: 0.9
    property real ch: 0.9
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
                if (String(m.detail).indexOf("busy") >= 0)
                    page.win.toast(I18n.tr("The printer says it is busy. If it is not printing, switch it off and on, then scan again."));
                else if (String(m.detail).indexOf("cancelled") < 0)
                    page.win.toast(I18n.tr("The scan did not work: %1").arg(String(m.detail).replace(/^scan:/, "")));

                return ;
            }
            page.pages = page.pages.concat([m.path]);
            page.showing = page.pages.length - 1;
        });
    }

    // the page shown, one place earlier (-1) or later (+1)
    function move(d) {
        const i = page.showing, j = i + d;
        if (i < 0 || j < 0 || j >= page.pages.length)
            return ;

        const list = page.pages.slice();
        const t = list[i];
        list[i] = list[j];
        list[j] = t;
        page.pages = list;
        page.showing = j;
    }

    function startCrop() {
        page.cx = 0.05;
        page.cy = 0.05;
        page.cw = 0.9;
        page.ch = 0.9;
        page.cropping = true;
    }

    function applyCrop() {
        const i = page.showing;
        page.cropping = false;
        page.app.call("scanCrop", {
            "path": page.pages[i],
            "x": page.cx,
            "y": page.cy,
            "w": page.cw,
            "h": page.ch
        }, (m) => {
            if (m.ok === false) {
                page.win.toast(page.win.trouble(m));
                return ;
            }
            const list = page.pages.slice();
            list[i] = m.path;
            page.pages = list;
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
            Qt.openUrlExternally("file://" + encodeURI(m.saved[0].replace(/\/[^/]*$/, "")).replace(/#/g, "%23").replace(/\?/g, "%3F"));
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
                        id: shot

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

                    // the crop box over the picture as drawn: dim outside, corners to drag
                    Item {
                        id: cropArea

                        visible: page.cropping
                        x: (shot.width - shot.paintedWidth) / 2
                        y: (shot.height - shot.paintedHeight) / 2
                        width: shot.paintedWidth
                        height: shot.paintedHeight

                        Rectangle {
                            id: box

                            x: page.cx * cropArea.width
                            y: page.cy * cropArea.height
                            width: page.cw * cropArea.width
                            height: page.ch * cropArea.height
                            color: "transparent"
                            border.width: Theme.dp(2)
                            border.color: Theme.primary

                            // move the whole box
                            MouseArea {
                                property real ox: 0
                                property real oy: 0

                                anchors.fill: parent
                                cursorShape: Qt.SizeAllCursor
                                onPressed: (e) => {
                                    ox = e.x;
                                    oy = e.y;
                                }
                                onPositionChanged: (e) => {
                                    page.cx = Math.max(0, Math.min(1 - page.cw, page.cx + (e.x - ox) / cropArea.width));
                                    page.cy = Math.max(0, Math.min(1 - page.ch, page.cy + (e.y - oy) / cropArea.height));
                                }
                            }

                        }

                        Repeater {
                            // the four corners: which edges each one moves
                            model: [[0, 0], [1, 0], [0, 1], [1, 1]]

                            delegate: Rectangle {
                                required property var modelData

                                x: box.x + modelData[0] * box.width - width / 2
                                y: box.y + modelData[1] * box.height - height / 2
                                width: Theme.dp(22)
                                height: Theme.dp(22)
                                radius: width / 2
                                color: Theme.primary
                                border.width: Theme.dp(3)
                                border.color: Theme.surfaceContainer

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -Theme.dp(8)
                                    cursorShape: modelData[0] === modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                                    onPositionChanged: (e) => {
                                        const p = mapToItem(cropArea, e.x, e.y);
                                        const fx = Math.max(0, Math.min(1, p.x / cropArea.width)), fy = Math.max(0, Math.min(1, p.y / cropArea.height));
                                        const min = 0.05;
                                        if (modelData[0] === 0) {
                                            const right = page.cx + page.cw;
                                            page.cx = Math.min(fx, right - min);
                                            page.cw = right - page.cx;
                                        } else {
                                            page.cw = Math.max(min, fx - page.cx);
                                        }
                                        if (modelData[1] === 0) {
                                            const bottom = page.cy + page.ch;
                                            page.cy = Math.min(fy, bottom - min);
                                            page.ch = bottom - page.cy;
                                        } else {
                                            page.ch = Math.max(min, fy - page.cy);
                                        }
                                    }
                                }

                            }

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

                // what to do with the page shown
                Flow {
                    visible: page.showing >= 0 && !page.scanning
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.dp(8)

                    Button {
                        visible: page.cropping
                        variant: "filled"
                        icon: "check"
                        text: I18n.tr("Crop")
                        onClicked: page.applyCrop()
                    }

                    Button {
                        visible: page.cropping
                        variant: "text"
                        icon: "close"
                        text: I18n.tr("Cancel")
                        onClicked: page.cropping = false
                    }

                    Button {
                        visible: !page.cropping
                        variant: "tonal"
                        icon: "crop"
                        text: I18n.tr("Crop")
                        onClicked: page.startCrop()
                    }

                    Button {
                        visible: !page.cropping && page.pages.length > 1
                        variant: "tonal"
                        icon: "arrow_back"
                        text: I18n.tr("Earlier")
                        disabled: page.showing <= 0
                        onClicked: page.move(-1)
                    }

                    Button {
                        visible: !page.cropping && page.pages.length > 1
                        variant: "tonal"
                        icon: "arrow_forward"
                        text: I18n.tr("Later")
                        disabled: page.showing >= page.pages.length - 1
                        onClicked: page.move(1)
                    }

                    Button {
                        visible: !page.cropping
                        variant: "text"
                        danger: true
                        icon: "delete"
                        text: I18n.tr("Leave this page out")
                        onClicked: page.drop(page.showing)
                    }

                }

                // the pages so far, in the order they will be saved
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
                                onClicked: {
                                    page.cropping = false;
                                    page.showing = thumb.index;
                                }
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.margins: Theme.dp(4)
                                width: Theme.dp(20)
                                height: Theme.dp(20)
                                radius: Theme.dp(10)
                                color: Theme.primaryContainer

                                LText {
                                    anchors.centerIn: parent
                                    role: "labelSmall"
                                    weight: 700
                                    color: Theme.fgPrimaryContainer
                                    text: thumb.index + 1
                                }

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

                        // one page: a picture or a pdf; several are one document, a pdf
                        LText {
                            visible: page.pages.length > 1
                            width: parent.width
                            role: "bodyMedium"
                            color: Theme.subtext
                            wrapMode: Text.Wrap
                            text: I18n.tr("Saved as one PDF, in this order")
                        }

                        ButtonGroup {
                            visible: page.pages.length === 1
                            options: [{
                                "key": "pdf",
                                "label": "PDF" // i18n-skip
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
