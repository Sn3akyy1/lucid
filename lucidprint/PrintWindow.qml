import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.lucidlumen
import qs.lucidui

// the printers window: a head with the page's title and its one main action,
// and the pages on a sunken pane under it. going to adding a printer or to a
// printer's options slides the pane sideways, the back arrow slides it home
FloatingWindow {
    id: win

    required property var app
    property string startPage: ""
    // "home" | "add" | "options"
    property string page: win.startPage === "add" ? "add" : (win.startPage.indexOf("options:") === 0 ? "options" : "home")
    // the printer the options page is about
    property string printerName: win.startPage.indexOf("options:") === 0 ? win.startPage.slice(8) : ""
    readonly property int pageIndex: ["home", "add", "options"].indexOf(win.page)

    function go(key, name) {
        if (name !== undefined)
            win.printerName = name;

        win.page = key;
    }

    function present(key) {
        // "options:<queue>" opens that printer's options, as a notice about it would
        if (key.indexOf("options:") === 0)
            win.go("options", key.slice(8));
        else if (key === "add" || key === "home")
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
                    visible: win.page !== "home"
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "arrow_back"
                    size: "m"
                    tooltip: I18n.tr("Back to printers")
                    onClicked: win.go("home")
                }

                Image {
                    visible: win.page === "home"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.dp(36)
                    height: Theme.dp(36)
                    sourceSize: Qt.size(width * 2, height * 2)
                    source: Qt.resolvedUrl("print.svg")
                    smooth: true
                }

                LText {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "headlineSmall"
                    weight: 560
                    text: {
                        if (win.page === "add")
                            return I18n.tr("Add a printer");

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

            Item {
                width: pane.width * 3
                height: pane.height
                x: -win.pageIndex * pane.width

                HomePage {
                    x: 0
                    width: pane.width
                    height: pane.height
                    app: win.app
                    win: win
                }

                AddPage {
                    x: pane.width
                    width: pane.width
                    height: pane.height
                    app: win.app
                    win: win
                    shown: win.page === "add"
                }

                OptionsPage {
                    x: pane.width * 2
                    width: pane.width
                    height: pane.height
                    app: win.app
                    win: win
                    printer: win.app.printer(win.printerName)
                    shown: win.page === "options"
                }

                Behavior on x {
                    NumberAnimation {
                        duration: Theme.durMedium
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Theme.easeEmphasizedDecel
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
