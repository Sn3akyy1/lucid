import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.lucidui

Column {
    id: page

    readonly property var blurbs: ({
        "special": I18n.tr("shows it, and puts away any other workspace that is up. %1 parks the window you are in here, and sends it back out again.", Specials.keysText(Specials.stashKeys)),
        "music": I18n.tr("puts your player over whatever you are doing."),
        "comms": I18n.tr("brings up chat and mail, out of the way until you want them."),
        "todo": I18n.tr("brings up your list, wherever you are."),
        "sysmon": I18n.tr("shows what the machine is up to.")
    })
    readonly property var kinds: ({
        "music": I18n.tr("music players"),
        "comms": I18n.tr("chat and mail apps"),
        "todo": I18n.tr("to-do apps"),
        "sysmon": I18n.tr("system monitors")
    })

    // the marks offered for a workspace you make, in the order they are shown
    readonly property var glyphChoices: ["apps", "layers", "web", "mail", "chat", "code", "terminal", "edit_note", "checklist", "content_paste", "music_note", "graphic_eq", "movie", "videocam", "tv", "photo_library", "sports_esports", "folder", "archive", "build", "settings", "monitor_heart", "host", "security", "print", "mic"].filter((g) => {
        return Specials.glyphs[g] !== undefined;
    })
    // "" hides the form, "+" is a new workspace, anything else the one being edited
    property string formKey: ""
    property string formName: ""
    property string formGlyph: "apps"
    readonly property bool formNew: page.formKey === "+"

    function openForm(key) {
        const s = key === "+" ? null : Specials.space(key);
        page.formName = s ? s.label : "";
        page.formGlyph = s ? s.glyph : "apps";
        page.formKey = key;
        nameField.focusInput();
    }

    function submitForm() {
        const name = page.formName.trim();
        if (name === "")
            return ;

        if (page.formNew) {
            const key = Specials.create(name, page.formGlyph);
            page.formKey = "";
            // straight on to its key, which is the one thing it cannot work without
            if (key !== "")
                Keybinds.newRequested(Specials.newBind(key));

        } else {
            Specials.rename(page.formKey, name, page.formGlyph);
            page.formKey = "";
        }
    }

    function blurb(key) {
        if (page.blurbs[key] !== undefined)
            return page.blurbs[key];

        const names = Specials.chosenNames(key);
        return names.length > 0 ? "brings up " + names.join(", ") + "." : "brings up the apps you give it below.";
    }

    function keyLine(key) {
        const keys = Specials.keysOf(key);
        return (keys.length > 0 ? Specials.keysText(keys) : I18n.tr("No key yet. Its key")) + " " + page.blurb(key);
    }

    function known(key) {
        const names = [];
        for (const a of Specials.catalog[key] || []) {
            if (names.indexOf(a.name) === -1)
                names.push(a.name);

        }
        return names.length > 1 ? names.slice(0, -1).join(", ") + " or " + names[names.length - 1] : names.join("");
    }

    spacing: Theme.dp(26)

    SettingCard {
        visible: Specials.moduleProbed && !Specials.moduleInstalled

        SettingRow {
            title: I18n.tr("The keys are not set up")
            warning: I18n.tr("These workspaces come with Lucid's Hyprland config, and yours does not load it. Run the installer with --with-hypr, or copy modules/specials.lua and the special workspace binds from Lucid's modules/binds.lua into your own.")
            showDivider: false
        }

    }

    SettingCard {
        title: I18n.tr("WORKSPACES")
        subtitle: I18n.tr("Each one slides over the workspace you are on, and the same keys put it away again.")

        Repeater {
            model: Specials.spaces.map((s) => {
                return s.key;
            })

            SettingRow {
                id: spaceRow

                required property string modelData
                // a deleted workspace's row outlives it for a moment
                readonly property var space: Specials.space(modelData) || {
                    "key": modelData,
                    "label": "",
                    "own": true,
                    "apps": ""
                }
                readonly property var bind: Specials.bindOf(modelData)

                title: space.label
                resetKey: space.own ? "" : space.pref
                description: page.keyLine(modelData)

                Row {
                    spacing: Theme.dp(4)

                    M3Button {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Specials.keysOf(spaceRow.modelData).length === 0 && Keybinds.loaded && !Keybinds.missing
                        text: spaceRow.bind ? I18n.tr("Edit key") : I18n.tr("Set a key")
                        variant: "text"
                        onClicked: {
                            if (spaceRow.bind)
                                Keybinds.editRequested(spaceRow.bind.id);
                            else
                                Keybinds.newRequested(Specials.newBind(spaceRow.modelData));
                        }
                    }

                    M3IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: spaceRow.space.own === true
                        iconPath: "edit"
                        onClicked: page.openForm(spaceRow.modelData)
                    }

                    M3IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: spaceRow.space.own === true
                        destructive: true
                        iconPath: "delete"
                        onClicked: Prefs.askConfirm("Delete " + spaceRow.space.label + "?", "Its windows come back to the workspace you are on" + (spaceRow.bind ? ", and its key (" + Keybinds.tokens(spaceRow.bind.keys).join(" + ") + ") is removed from keybinds.json" : "") + ".", "Delete", "special-delete:" + spaceRow.modelData)
                    }

                    M3Switch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Specials.isOn(spaceRow.modelData)
                        onToggled: (v) => {
                            return Specials.setOn(spaceRow.modelData, v);
                        }
                    }

                }

            }

        }

        SettingRow {
            visible: page.formKey === ""
            title: I18n.tr("Make your own")
            description: I18n.tr("A workspace of your own, with its own key, mark and apps.")
            showDivider: false

            M3Button {
                text: I18n.tr("New workspace")
                variant: "tonal"
                iconPath: "add"
                onClicked: page.openForm("+")
            }

        }

        SettingRow {
            visible: page.formKey !== ""
            title: page.formNew ? I18n.tr("New workspace") : I18n.tr("Edit %1", (Specials.space(page.formKey) || {
                "label": ""
            }).label)
            description: page.formNew ? I18n.tr("A name, and the mark it shows in the bar. Its key comes next, and its apps are added below.") : I18n.tr("A name, and the mark it shows in the bar.")
            stacked: true
            showDivider: false

            Column {
                width: parent.width
                spacing: Theme.dp(16)

                M3TextField {
                    id: nameField

                    width: Math.min(parent.width, Theme.dp(360))
                    placeholder: I18n.tr("Notes")
                    text: page.formName
                    commitOnBlur: false
                    error: page.formName.length > 0 && page.formName.trim() === ""
                    onEdited: (v) => {
                        return page.formName = v;
                    }
                    onAccepted: (v) => {
                        page.formName = v;
                        page.submitForm();
                    }
                    onCancelled: page.formKey = ""
                }

                Flow {
                    width: parent.width
                    spacing: Theme.dp(6)

                    Repeater {
                        model: page.glyphChoices

                        Rectangle {
                            id: glyphTile

                            required property string modelData
                            readonly property bool picked: page.formGlyph === modelData

                            width: Theme.dp(40)
                            height: Theme.dp(40)
                            radius: Theme.radiusSm
                            color: glyphTile.picked ? Theme.accent : (glyphArea.containsMouse ? Theme.bgHover : Theme.bgTile)

                            Icon {
                                anchors.centerIn: parent
                                name: Specials.glyphName(glyphTile.modelData)
                                size: Theme.dp(22)
                                fill: 1
                                color: glyphTile.picked ? Theme.fgAccent : Theme.subtext
                            }

                            MouseArea {
                                id: glyphArea

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.formGlyph = glyphTile.modelData
                            }

                        }

                    }

                }

                Row {
                    spacing: Theme.dp(8)

                    M3Button {
                        text: page.formNew ? I18n.tr("Create") : I18n.tr("Save")
                        variant: "filled"
                        enabled: page.formName.trim() !== ""
                        onClicked: page.submitForm()
                    }

                    M3Button {
                        text: I18n.tr("Cancel")
                        variant: "text"
                        onClicked: page.formKey = ""
                    }

                }

            }

        }

    }

    SettingCard {
        title: I18n.tr("APPS")
        subtitle: I18n.tr("The key starts whichever of these is not running yet. Anything else you open while a workspace is up stays in it too.")

        Repeater {
            model: ["music", "comms", "todo", "sysmon"].concat(Specials.ownSpaces.map((s) => {
                return s.key;
            }))

            SettingRow {
                id: appsRow

                required property string modelData
                // a deleted workspace's row outlives it for a moment
                readonly property var space: Specials.space(modelData) || {
                    "key": modelData,
                    "label": "",
                    "own": true,
                    "apps": ""
                }
                readonly property var apps: {
                    const out = (Specials.available[modelData] || []).map((a) => {
                        return a.id;
                    });
                    // an added app is only in the list while it is ticked
                    for (const id of Specials.chosen(modelData)) {
                        if (Specials.isCustom(id) && out.indexOf(id) === -1)
                            out.push(id);

                    }
                    return out;
                }

                title: space.label
                resetKey: space.own ? "" : space.apps
                stacked: true
                enabled: Specials.isOn(modelData)
                disabledReason: I18n.tr("%1 is switched off above, so its key does nothing.", space.label)
                description: apps.length > 0 ? "" : (space.own ? I18n.tr("Nothing yet. Add the apps its key should bring up.") : I18n.tr("None of the %1 Lucid knows are installed: %2.", page.kinds[modelData], page.known(modelData)))

                Column {
                    width: parent.width
                    spacing: Theme.dp(14)

                    Repeater {
                        model: appsRow.apps

                        CheckLine {
                            required property string modelData
                            readonly property var app: Specials.appById(appsRow.modelData, modelData)

                            label: app ? app.name : modelData
                            icon: Specials.iconOf(appsRow.modelData, modelData)
                            enabled: appsRow.enabled
                            checked: Specials.isChosen(appsRow.modelData, modelData)
                            onToggled: Specials.setChosen(appsRow.modelData, modelData, !checked)
                        }

                    }

                    M3Button {
                        text: I18n.tr("Add an app")
                        variant: "text"
                        iconPath: "add"
                        enabled: appsRow.enabled
                        onClicked: Prefs.appPickerRequested(appsRow.modelData)
                    }

                }

            }

        }

    }

    Process {
        id: notesPicker

        stdout: StdioCollector {
            onStreamFinished: {
                const dir = this.text.trim();
                if (dir !== "")
                    Prefs.deskNotesFolder = dir;

            }
        }

    }

    SettingCard {
        title: I18n.tr("DESK")

        SettingRow {
            title: I18n.tr("A desk in the scratchpad")
            resetKey: "deskEnabled"
            enabled: Specials.isOn("special")
            disabledReason: I18n.tr("The scratchpad is switched off above.")
            description: I18n.tr("Sticky notes and a marker come up with the scratchpad, one desk per screen. The card on the right edge opens the drawer.")

            M3Switch {
                checked: Prefs.deskEnabled
                onToggled: (v) => {
                    return Prefs.deskEnabled = v;
                }
            }

        }

        SettingRow {
            title: I18n.tr("Documents folder")
            resetKey: "deskNotesFolder"
            enabled: Prefs.deskEnabled
            description: Desk.notesDir.replace(Quickshell.env("HOME"), "~")

            Row {
                spacing: Theme.dp(8)

                M3Button {
                    text: I18n.tr("Open")
                    variant: "text"
                    onClicked: Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\" && xdg-open \"$1\"", "sh", Desk.notesDir])
                }

                M3Button {
                    text: notesPicker.running ? I18n.tr("Choosing…") : I18n.tr("Change…")
                    enabled: !notesPicker.running
                    onClicked: {
                        notesPicker.command = ["python3", Qt.resolvedUrl("pickfile.py").toString().replace("file://", ""), "--directory", "--title", I18n.tr("Keep documents in"), "--file", Desk.notesDir];
                        notesPicker.running = true;
                    }
                }

            }

        }

    }

    SettingCard {
        title: I18n.tr("BEHAVIOUR")

        SettingRow {
            title: I18n.tr("Keep apps in their workspace")
            resetKey: "specialKeepApps"
            description: I18n.tr("The apps picked above always open inside their workspace, from the launcher and the dock too, and the key pulls them back in if you moved them out.")

            M3Switch {
                checked: Prefs.specialKeepApps
                onToggled: (v) => {
                    return Prefs.specialKeepApps = v;
                }
            }

        }

        SettingRow {
            title: I18n.tr("Put away on workspace change")
            resetKey: "specialHideOnSwitch"
            description: I18n.tr("Switching to another workspace hides whatever is up, instead of carrying it along over the next one.")

            M3Switch {
                checked: Prefs.specialHideOnSwitch
                onToggled: (v) => {
                    return Prefs.specialHideOnSwitch = v;
                }
            }

        }

        SettingRow {
            title: I18n.tr("Dim behind")
            resetKey: "specialDim"
            description: I18n.tr("How far the workspace underneath darkens while one is up.")
            stacked: true

            M3Slider {
                width: parent.width
                from: 0
                to: 60
                stepSize: 5
                suffix: "%"
                value: Math.round(Prefs.specialDim * 100)
                onMoved: (v) => {
                    return Prefs.specialDim = v / 100;
                }
            }

        }

        SettingRow {
            title: I18n.tr("Blur behind")
            resetKey: "specialBlur"
            description: I18n.tr("Blur the workspace underneath as well. It is redrawn blurred on every frame while one is up, so it costs more than dimming alone.")

            M3Switch {
                checked: Prefs.specialBlur
                onToggled: (v) => {
                    return Prefs.specialBlur = v;
                }
            }

        }

        SettingRow {
            title: I18n.tr("Margin around")
            resetKey: "specialGaps"
            description: I18n.tr("Room between the windows and the edges of the screen, so what is underneath shows around them like a card. At 0 they keep the gaps of any other workspace.")
            stacked: true
            showDivider: false

            M3Slider {
                width: parent.width
                from: 0
                to: 200
                stepSize: 10
                suffix: " px"
                value: Prefs.specialGaps
                onMoved: (v) => {
                    return Prefs.specialGaps = Math.round(v);
                }
            }

        }

    }

    SettingCard {
        title: I18n.tr("RESET")

        SettingRow {
            title: I18n.tr("Reset special workspaces")
            description: I18n.tr("Every workspace back on, each one back to the first of its apps that is installed, and the behaviour above back to how it ships. The workspaces you made stay as they are.")
            showDivider: false

            M3Button {
                text: I18n.tr("Reset")
                variant: "text"
                destructive: true
                onClicked: Prefs.askReset(I18n.tr("Reset special workspaces?"), I18n.tr("Every workspace goes back on, each one back to the first of its apps that is installed, and the behaviour settings back to how they ship."), Prefs.resetSpecialsToken)
            }

        }

    }

}
