import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Io
import qs
import qs.lucidui

Item {
    id: picker

    readonly property int wheelStep: 190
    property bool shown: false
    // what qt lists plus the files added here, which qt has not read yet
    readonly property var families: UserFonts.all()
    property string filter: ""
    property string note: ""
    // the family to bring into view once its file has loaded
    property string reveal: ""
    readonly property bool busy: addProc.running || pick.running
    readonly property var matches: {
        var q = picker.filter.trim().toLowerCase();
        if (q === "")
            return picker.families;

        var out = [];
        for (var i = 0; i < picker.families.length; i++) {
            if (picker.families[i].toLowerCase().indexOf(q) !== -1)
                out.push(picker.families[i]);

        }
        return out;
    }

    function open() {
        picker.filter = "";
        picker.note = "";
        picker.shown = true;
        searchInput.forceActiveFocus();
        var idx = picker.matches.indexOf(Theme.fontFamily);
        list.positionViewAtIndex(idx < 0 ? 0 : idx, ListView.Center);
        // a font dropped in while the shell was running shows up here too
        UserFonts.refresh();
    }

    function dismiss() {
        picker.shown = false;
    }

    function choose(family) {
        Prefs.fontFamily = family;
        picker.dismiss();
    }

    function addFonts() {
        picker.note = I18n.tr("Choosing files…");
        picker.pick.command = ["python3", Qt.resolvedUrl("pickfile.py").toString().replace("file://", ""), "--multiple", "--title", I18n.tr("Add fonts"), "--filter", "Fonts=font/ttf,font/otf,font/collection"];
        picker.pick.running = true;
    }

    function install(paths) {
        if (paths.length === 0) {
            picker.note = "";
            return ;
        }
        picker.note = I18n.tr("Adding…");
        addProc.command = ["python3", Quickshell.shellPath("lucidprefs/fonttool.py"), "install"].concat(paths);
        addProc.running = true;
    }

    function reason(why, detail) {
        if (why === "missing")
            return I18n.tr("the file is gone");

        if (why === "format")
            return I18n.tr("this desktop installs .ttf, .otf and .ttc files");

        if (why === "unreadable")
            return I18n.tr("there is no font inside it");

        return detail !== "" ? detail : I18n.tr("could not copy it");
    }

    function report(text) {
        var d = {
        };
        try {
            d = JSON.parse(text.trim() || "{}");
        } catch (e) {
            picker.note = I18n.tr("Could not read what happened. The font was not added.");
            return ;
        }
        var failed = d.failed || [];
        var added = d.added || [];
        if (failed.length > 0) {
            var f = failed[0];
            var name = String(f.path).split("/").pop();
            picker.note = I18n.tr("Could not add %1: %2").arg(name).arg(picker.reason(f.why, f.detail || ""));
            return ;
        }
        if (added.length > 0) {
            var names = [];
            for (var i = 0; i < added.length; i++) names.push(added[i].family);

            searchInput.text = "";
            picker.reveal = names[0];
            picker.note = I18n.tr("Added") + ": " + names.join(", ");
            UserFonts.refresh();
            return ;
        }
        picker.note = I18n.tr("Already installed.");
    }

    onFamiliesChanged: {
        if (picker.reveal === "")
            return ;

        var idx = picker.matches.indexOf(picker.reveal);
        if (idx < 0)
            return ;

        list.positionViewAtIndex(idx, ListView.Center);
        picker.reveal = "";
    }

    anchors.fill: parent
    visible: picker.shown || picker.opacity > 0.01
    opacity: picker.shown ? 1 : 0

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.cShadow, 0.55)

        MouseArea {
            anchors.fill: parent
            onClicked: picker.dismiss()
        }

        // the pane behind is still scrollable, so the dimmer has to eat these
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: (event) => {
                return event.accepted = true;
            }
        }

    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(Theme.dp(460), picker.width - Theme.dp(80))
        height: Math.min(Theme.dp(520), picker.height - Theme.dp(80))
        radius: Theme.radiusXl
        color: Theme.bgHigh
        clip: true
        scale: picker.shown ? 1 : 0.92

        MouseArea {
            anchors.fill: parent
        }

        Text {
            id: cardTitle

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Theme.dp(22)
            text: I18n.tr("Interface font")
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontHeadlineSm
            font.variableAxes: Theme.axes(Theme.fontHeadlineSm, 520, 0)
            font.weight: Font.Medium
        }

        Rectangle {
            id: searchBox

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: cardTitle.bottom
            anchors.leftMargin: Theme.dp(22)
            anchors.rightMargin: Theme.dp(22)
            anchors.topMargin: Theme.dp(14)
            height: Theme.dp(46)
            radius: Theme.shapeLg
            color: Theme.bgSunken
            border.width: searchInput.activeFocus ? 2 : 1
            border.color: searchInput.activeFocus ? Theme.accent : Theme.outlineStrong

            TextInput {
                id: searchInput

                anchors.fill: parent
                anchors.leftMargin: Theme.dp(12)
                anchors.rightMargin: Theme.dp(12)
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBodyLg
                font.variableAxes: Theme.axes(Theme.fontBodyLg, 420, 0)
                selectByMouse: true
                selectionColor: Theme.accent
                selectedTextColor: Theme.fgAccent
                clip: true
                onTextChanged: picker.filter = searchInput.text
                Keys.onEscapePressed: picker.dismiss()
                Keys.onReturnPressed: {
                    if (picker.matches.length > 0)
                        picker.choose(picker.matches[0]);

                }
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: Theme.dp(12)
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.tr("Search %1 installed fonts", picker.families.length)
                color: Theme.subtextDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBodyLg
                font.variableAxes: Theme.axes(Theme.fontBodyLg, 420, 0)
                visible: searchInput.text === ""
            }

        }

        ListView {
            id: list

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: searchBox.bottom
            anchors.bottom: footer.top
            anchors.margins: Theme.dp(12)
            anchors.topMargin: Theme.dp(10)
            anchors.bottomMargin: Theme.dp(8)
            clip: true
            model: picker.matches
            boundsBehavior: Flickable.StopAtBounds
            flickDeceleration: 6000
            maximumFlickVelocity: 9000
            cacheBuffer: 400

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (event) => {
                    event.accepted = true;
                    var maxY = Math.max(0, list.contentHeight - list.height);
                    var base = listScroll.running ? listScroll.to : list.contentY;
                    var target = Math.max(0, Math.min(maxY, base - (event.angleDelta.y / 120) * picker.wheelStep));
                    if (target === base)
                        return ;

                    listScroll.stop();
                    listScroll.from = list.contentY;
                    listScroll.to = target;
                    listScroll.start();
                }
            }

            NumberAnimation {
                id: listScroll

                target: list
                property: "contentY"
                duration: Theme.ms(170)
                easing.type: Easing.OutCubic
            }

            ScrollBar.vertical: ScrollBar {
                id: listBar

                policy: ScrollBar.AlwaysOn
                width: Theme.dp(10)

                contentItem: Rectangle {
                    implicitWidth: listBar.hovered || listBar.pressed ? Theme.dp(8) : Theme.dp(5)
                    radius: width / 2
                    color: listBar.pressed ? Theme.accent : (listBar.hovered ? Theme.alpha(Theme.text, 0.4) : Theme.alpha(Theme.text, 0.2))

                    Behavior on implicitWidth {
                        NumberAnimation {
                            duration: Theme.durQuick
                        }

                    }

                }

                background: Rectangle {
                    color: "transparent"
                }

            }

            delegate: Rectangle {
                id: fontRow

                required property string modelData
                readonly property bool current: fontRow.modelData === Theme.fontFamily

                width: list.width - Theme.dp(14)
                height: Theme.dp(50)
                radius: height / 2
                color: fontRow.current ? Theme.accentContainer : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.dp(14)
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.dp(14)
                    anchors.verticalCenter: parent.verticalCenter
                    text: fontRow.modelData
                    font.family: fontRow.modelData
                    font.pixelSize: Theme.fontBodyLg
                    color: fontRow.current ? Theme.text : Theme.subtext
                    elide: Text.ElideRight
                }

                StateLayer {
                    radius: parent.radius
                    onClicked: picker.choose(fontRow.modelData)
                }

                Behavior on color {
                    enabled: !Theme.paletteSwap

                    ColorAnimation {
                        duration: Theme.durQuick
                    }

                }

            }

        }

        Rectangle {
            id: footer

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.dp(58)
            color: "transparent"

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Theme.dp(16)
                anchors.rightMargin: Theme.dp(16)
                height: 1
                color: Theme.alpha(Theme.text, 0.08)
            }

            Row {
                id: footerRow

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Theme.dp(6)
                anchors.rightMargin: Theme.dp(16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.dp(4)

                M3Button {
                    id: addButton

                    text: I18n.tr("Add fonts…")
                    iconPath: "add"
                    variant: "text"
                    enabled: !picker.busy
                    onClicked: picker.addFonts()
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, footerRow.width - addButton.width - footerRow.spacing)
                    text: picker.note
                    visible: text !== ""
                    color: Theme.subtext
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontBodySm
                    font.variableAxes: Theme.axes(Theme.fontBodySm, 420, 0)
                    elide: Text.ElideRight
                }

            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durMedium
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durShort
            easing.type: Theme.easeStandard
        }

    }

    Process {
        id: pick

        command: []

        stdout: StdioCollector {
            onStreamFinished: {
                var paths = this.text.split("\n").map(function (line) {
                    return line.trim();
                }).filter(function (line) {
                    return line !== "";
                });
                picker.install(paths);
            }
        }

    }

    Process {
        id: addProc

        command: []

        stdout: StdioCollector {
            onStreamFinished: picker.report(this.text)
        }

        stderr: SplitParser {
            onRead: (line) => console.warn("fonttool: " + line)
        }

    }

}
