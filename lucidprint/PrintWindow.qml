import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.lucidicons
import qs.lucidlumen
import qs.lucidui

// the printers window: a head with the page's title and its one main action,
// and the pages on a sunken pane under it. going to adding a printer or to a
// printer's options slides the pane sideways, the back arrow slides it home
FloatingWindow {
    id: win

    // how a page slides in and out
    component PageSlide: NumberAnimation {
        duration: Theme.durMedium
        easing.type: Easing.Bezier
        easing.bezierCurve: Theme.easeEmphasizedDecel
    }

    required property var app
    property string startPage: ""
    // "home" | "add" | "options"
    // "home" | "add" | "options" | "lamp"; "options:<queue>" and "lamp:<queue>" name a printer
    property string page: win.startPage.split(":")[0] || "home"
    // the printer the options and lamp pages are about
    property string printerName: win.startPage.indexOf(":") > 0 ? win.startPage.slice(win.startPage.indexOf(":") + 1) : ""
    // what a dropdown's menu hangs from
    readonly property Item host: root
    readonly property int pageIndex: Math.max(0, ["home", "add", "options", "lamp", "scan"].indexOf(win.page))
    // the two sections, printing and scanning; the rest are pages within printing
    readonly property bool top: win.page === "home" || win.page === "scan"
    // the page sliding out, and the one shown before this change. only these two
    // are drawn: a jump past the pages between them must not show them going by
    property int fromIndex: -1
    property int _shownIndex: -1

    // a page's place: on screen, or waiting on the side it comes in from
    function slotX(i) {
        return i === win.pageIndex ? 0 : (i < win.pageIndex ? -pane.width : pane.width);
    }

    onPageIndexChanged: {
        win.fromIndex = win._shownIndex;
        win._shownIndex = win.pageIndex;
    }
    Component.onCompleted: win._shownIndex = win.pageIndex

    function go(key, name) {
        if (name !== undefined)
            win.printerName = name;

        win.page = key;
    }

    function present(key) {
        // "options:<queue>" or "lamp:<queue>" open that page for one printer, as a notice does
        const colon = key.indexOf(":");
        if (colon > 0)
            win.go(key.slice(0, colon), key.slice(colon + 1));
        else if (key === "add" || key === "home" || key === "scan")
            win.go(key);

        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].appId === "lucid.print") {
                list[i].activate();
                break;
            }
        }
    }

    function toast(message) {
        snack.show(message, "", null);
    }

    // a failed reply, in words for whoever is looking at the window
    function trouble(m) {
        if (!m || m.ok !== false)
            return "";

        if (m.error === "denied")
            return I18n.tr("That needs the administrator password");

        if (m.error === "bus")
            return I18n.tr("The printer helper is not answering (cups-pk-helper)");

        if (String(m.detail || "").indexOf("install:") === 0)
            return I18n.tr("The driver could not be installed");

        return I18n.tr("That did not work: %1").arg(m.detail || m.error);
    }

    title: I18n.tr("Printers")
    visible: true
    // a surface created fully opaque keeps qtwayland's opaque region for the life
    // of the process and hyprland never blurs it, so stay one step under solid
    color: Theme.alpha(Theme.bg, Math.min(Theme.bg.a, 254 / 255))
    implicitWidth: Theme.dp(1040)
    implicitHeight: Theme.dp(720)
    minimumSize.width: Theme.dp(560)
    minimumSize.height: Theme.dp(480)
    onClosed: win.app.closeWindow()

    Item {
        id: root

        anchors.fill: parent
        focus: true
        Keys.onPressed: (e) => {
            const ctrl = (e.modifiers & Qt.ControlModifier) !== 0;
            if (ctrl && (e.key === Qt.Key_W || e.key === Qt.Key_Q)) {
                win.app.closeWindow();
                e.accepted = true;
            } else if (e.key === Qt.Key_Escape && win.page !== "home") {
                win.go("home");
                e.accepted = true;
            }
        }

        // ---- the head
        Item {
            id: head

            anchors.left: parent.left
            anchors.right: parent.right
            height: Theme.dp(76)

            Row {
                anchors.left: parent.left
                anchors.leftMargin: Theme.dp(20)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(12)

                IconButton {
                    visible: !win.top
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "arrow_back"
                    size: "m"
                    tooltip: I18n.tr("Back to printers")
                    onClicked: win.go("home")
                }

                // gravity's print icon in the wallpaper's colours, or with legacy
                // icons on the file launchers show
                Item {
                    visible: win.top
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.dp(36)
                    height: Theme.dp(36)

                    TonalIcon {
                        visible: !win.app.legacyIcons
                        anchors.centerIn: parent
                        size: parent.width
                        slot: "app-print"
                        hovered: logoHover.hovered
                    }

                    Image {
                        visible: win.app.legacyIcons
                        anchors.fill: parent
                        sourceSize: Qt.size(width * 2, height * 2)
                        source: Qt.resolvedUrl("print.svg")
                        smooth: true
                    }

                    HoverHandler {
                        id: logoHover
                    }

                }

                Tabs {
                    visible: win.top
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.dp(300)
                    inline: true
                    options: [{
                        "key": "home",
                        "label": I18n.tr("Print"),
                        "icon": "print"
                    }, {
                        "key": "scan",
                        "label": I18n.trc("scanner", "Scan"),
                        "icon": "document_scanner"
                    }]
                    current: win.page
                    onPicked: (key) => {
                        return win.go(key);
                    }
                }

                LText {
                    visible: !win.top
                    anchors.verticalCenter: parent.verticalCenter
                    role: "headlineSmall"
                    weight: 560
                    text: {
                        if (win.page === "add")
                            return I18n.tr("Add a printer");

                        if (win.page === "lamp")
                            return I18n.tr("What is it saying?");

                        if (win.page === "options") {
                            const p = win.app.printer(win.printerName);
                            return p ? p.info : I18n.tr("Printer");
                        }
                        return I18n.tr("Printers");
                    }
                }

            }

            Button {
                visible: win.page === "home" && win.app.trouble === ""
                anchors.right: parent.right
                anchors.rightMargin: Theme.dp(20)
                anchors.verticalCenter: parent.verticalCenter
                variant: "filled"
                size: "m"
                icon: "add"
                text: I18n.tr("Add a printer")
                onClicked: win.go("add")
            }

        }

        // ---- the pages
        Rectangle {
            id: pane

            anchors.top: head.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Theme.dp(12)
            anchors.rightMargin: Theme.dp(12)
            anchors.bottomMargin: Theme.dp(12)
            color: Theme.withBlur(Theme.bgSunken)
            radius: Theme.shapeXl
            clip: true

            HomePage {
                x: win.slotX(0)
                visible: win.pageIndex === 0 || win.fromIndex === 0
                width: pane.width
                height: pane.height
                app: win.app
                win: win

                Behavior on x {
                    PageSlide {
                    }

                }

            }

            AddPage {
                x: win.slotX(1)
                visible: win.pageIndex === 1 || win.fromIndex === 1
                width: pane.width
                height: pane.height
                app: win.app
                win: win
                shown: win.page === "add"

                Behavior on x {
                    PageSlide {
                    }

                }

            }

            OptionsPage {
                x: win.slotX(2)
                visible: win.pageIndex === 2 || win.fromIndex === 2
                width: pane.width
                height: pane.height
                app: win.app
                win: win
                printer: win.app.printer(win.printerName)
                shown: win.page === "options"

                Behavior on x {
                    PageSlide {
                    }

                }

            }

            LampPage {
                x: win.slotX(3)
                visible: win.pageIndex === 3 || win.fromIndex === 3
                width: pane.width
                height: pane.height
                app: win.app
                win: win
                printer: win.app.printer(win.printerName)
                shown: win.page === "lamp"

                Behavior on x {
                    PageSlide {
                    }

                }

            }

            ScanPage {
                x: win.slotX(4)
                visible: win.pageIndex === 4 || win.fromIndex === 4
                width: pane.width
                height: pane.height
                app: win.app
                win: win
                shown: win.page === "scan"

                Behavior on x {
                    PageSlide {
                    }

                }

            }

        }

        Snackbar {
            id: snack

            z: 350
        }

    }

}
