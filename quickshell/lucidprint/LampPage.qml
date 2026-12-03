import QtQuick
import qs
import qs.lucidclock
import qs.lucidui

// what the printer's lamps are saying. you count the orange flashes, pick that
// number, and get the cause with a drawing of where to look and what to do.
// the table is Canon's own for the PIXMA MG2500 series (its online manual,
// "If an Error Occurs"); any other printer gets the general checks
Item {
    id: page

    required property var app
    required property var win
    property var printer: null
    property bool shown: false
    // the count picked: "a2" = the orange lamp twice, "b7" = both lamps taking turns 7 times
    property string pick: ""
    readonly property bool known: page.printer !== null && /MG25\d\d/i.test(page.printer.model + " " + page.printer.info)
    readonly property string press: I18n.tr("Press the printer's Black or Color button to carry on.")
    readonly property var table: [{
        "key": "a2",
        "flashes": 2,
        "causes": [{
            "code": "1000",
            "scene": "paper",
            "title": I18n.tr("No paper in the rear tray"),
            "steps": [I18n.tr("Put paper in the rear tray, the side to print on facing you."), I18n.tr("Slide the paper guide against the edge of the stack."), page.press]
        }]
    }, {
        "key": "a3",
        "flashes": 3,
        "causes": [{
            "code": "1300",
            "scene": "jam",
            "title": I18n.tr("Paper jammed in the output slot"),
            "steps": [I18n.tr("Hold the stuck sheet with both hands and pull it out slowly."), I18n.tr("If it tears, open the cover and take out any piece left inside."), page.press]
        }, {
            "code": "1203",
            "scene": "cover",
            "title": I18n.tr("The cover was opened while printing"),
            "steps": [I18n.tr("Close the cover."), page.press]
        }]
    }, {
        "key": "a4",
        "flashes": 4,
        "causes": [{
            "code": "1687",
            "scene": "cartridge",
            "title": I18n.tr("A cartridge is not in properly"),
            "steps": [I18n.tr("Open the cover and wait for the holder to stop moving."), I18n.tr("Push each cartridge in until it clicks."), I18n.tr("Close the cover.")]
        }]
    }, {
        "key": "a5",
        "flashes": 5,
        "causes": [{
            "code": "1401",
            "scene": "cartridge",
            "title": I18n.tr("A cartridge is missing"),
            "steps": [I18n.tr("Open the cover and check both cartridges are in."), I18n.tr("Push each cartridge in until it clicks."), I18n.tr("Close the cover.")]
        }, {
            "code": "1403 · 1485",
            "scene": "cartridge",
            "title": I18n.tr("A cartridge is not one this printer takes"),
            "steps": [I18n.tr("Check the cartridge's model against the one the printer's manual names."), I18n.tr("Put in the right one and close the cover.")]
        }]
    }, {
        "key": "a8",
        "flashes": 8,
        "causes": [{
            "code": "1700 · 1701",
            "scene": "service",
            "title": I18n.tr("The ink absorber is almost full"),
            "steps": [I18n.tr("The pad that soaks up spare ink needs changing soon, by Canon's service."), I18n.tr("Until then you can usually carry on: press the printer's Black or Color button.")]
        }]
    }, {
        "key": "a9",
        "flashes": 9,
        "causes": [{
            "code": "1890",
            "scene": "tape",
            "title": I18n.tr("Packing tape is still on the holder"),
            "steps": [I18n.tr("Open the cover."), I18n.tr("Take off any tape or protective piece left on the cartridge holder."), I18n.tr("Close the cover.")]
        }]
    }, {
        "key": "a11",
        "flashes": 11,
        "causes": [{
            "code": "4102",
            "scene": "settings",
            "title": I18n.tr("The paper size or type does not match"),
            "steps": [I18n.tr("Cancel the job in the queue."), I18n.tr("Print it again choosing the paper that is in the tray.")]
        }]
    }, {
        "key": "a12",
        "flashes": 12,
        "causes": [{
            "code": "4100",
            "scene": "settings",
            "title": I18n.tr("This content cannot be printed"),
            "steps": [I18n.tr("Some Canon Creative Park content only prints with Canon's own ink. Cancel the job in the queue.")]
        }]
    }, {
        "key": "a13",
        "flashes": 13,
        "causes": [{
            "code": "1686",
            "scene": "ink",
            "title": I18n.tr("The ink may have run out"),
            "steps": [I18n.tr("Change the cartridge that ran out."), I18n.tr("Canon's guide for this code explains how to finish the job without changing it.")]
        }]
    }, {
        "key": "a14",
        "flashes": 14,
        "causes": [{
            "code": "1684",
            "scene": "cartridge",
            "title": I18n.tr("A cartridge is not recognised"),
            "steps": [I18n.tr("Take the cartridge out and put it back until it clicks."), I18n.tr("If it keeps happening, it may be damaged or not one this printer takes: change it.")]
        }]
    }, {
        "key": "a15",
        "flashes": 15,
        "causes": [{
            "code": "1682",
            "scene": "cartridge",
            "title": I18n.tr("A cartridge is not recognised"),
            "steps": [I18n.tr("Take the cartridge out and put it back until it clicks."), I18n.tr("If it keeps happening, it may be damaged or not one this printer takes: change it.")]
        }]
    }, {
        "key": "a16",
        "flashes": 16,
        "causes": [{
            "code": "1688",
            "scene": "ink",
            "title": I18n.tr("The ink has run out"),
            "steps": [I18n.tr("Change the cartridge that ran out."), I18n.tr("Canon's guide for this code explains how to finish the job without changing it.")]
        }]
    }, {
        "key": "b2",
        "flashes": 2,
        "alternate": true,
        "causes": [{
            "code": "5100",
            "scene": "service",
            "title": I18n.tr("The cartridge holder could not move"),
            "steps": [I18n.tr("Cancel the job in the queue and switch the printer off."), I18n.tr("Open the cover and take out anything in the holder's way: a scrap of paper, packing."), I18n.tr("Switch it on again. If it comes back, it needs Canon's service.")]
        }]
    }, {
        "key": "b7",
        "flashes": 7,
        "alternate": true,
        "causes": [{
            "code": "5B00 · 5B01",
            "scene": "service",
            "title": I18n.tr("The ink absorber is full"),
            "steps": [I18n.tr("The pad that soaks up spare ink is full and Canon's service has to change it."), I18n.tr("The printer will not print until then.")]
        }]
    }, {
        "key": "b10",
        "flashes": 10,
        "alternate": true,
        "causes": [{
            "code": "B200 · B201",
            "scene": "service",
            "title": I18n.tr("An error only Canon's service can fix"),
            "steps": [I18n.tr("Switch the printer off and unplug it."), I18n.tr("Contact Canon's service.")]
        }]
    }, {
        "key": "bx",
        "flashes": 0,
        "alternate": true,
        "causes": [{
            "code": "",
            "scene": "service",
            "title": I18n.tr("The printer has a fault"),
            "steps": [I18n.tr("Cancel the job in the queue and switch the printer off."), I18n.tr("Wait a minute and switch it on again."), I18n.tr("If the lamps take turns again, it needs Canon's service.")]
        }]
    }]
    readonly property var entry: page.table.find((t) => {
        return t.key === page.pick;
    }) || null

    // a printer that is not the MG2500: what to check on any of them
    readonly property var general: [{
        "scene": "paper",
        "title": I18n.tr("Paper"),
        "steps": [I18n.tr("Is there paper in the tray, and none stuck where it comes out?")]
    }, {
        "scene": "cover",
        "title": I18n.tr("Covers"),
        "steps": [I18n.tr("Are all its covers shut?")]
    }, {
        "scene": "ink",
        "title": I18n.tr("Ink"),
        "steps": [I18n.tr("Does its screen or a lamp say a cartridge is empty or missing?")]
    }]

    function codeLink(code) {
        return "https://ij.manual.canon/ij/webmanual/ErrorCode/MG2500%20series/EN/ERR/" + code.split(" ")[0] + ".html";
    }

    // two flashes (no paper) is the commonest, so it is shown to begin with
    onShownChanged: page.pick = page.shown && page.known ? "a2" : ""
    // the printer arrives after the page when the window opens straight on it
    onKnownChanged: {
        if (page.shown && page.known && page.pick === "")
            page.pick = "a2";

    }

    Scroller {
        id: scroller

        anchors.fill: parent
        contentHeight: col.implicitHeight + Theme.dp(56)

        Column {
            id: col

            x: (scroller.width - width) / 2
            y: Theme.dp(24)
            width: Math.min(scroller.width - Theme.dp(40), Theme.dp(720))
            spacing: Theme.dp(16)

            // ---- the count
            Column {
                visible: page.known
                width: parent.width
                spacing: Theme.dp(10)

                LText {
                    width: parent.width
                    role: "titleLarge"
                    weight: 600
                    wrapMode: Text.Wrap
                    text: I18n.tr("How many times does the orange lamp flash?")
                }

                LText {
                    width: parent.width
                    role: "bodyLarge"
                    color: Theme.subtext
                    wrapMode: Text.Wrap
                    text: I18n.tr("Count the flashes between two pauses.")
                }

                Flow {
                    width: parent.width
                    spacing: Theme.dp(8)

                    Repeater {
                        model: page.table.filter((t) => {
                            return !t.alternate;
                        })

                        delegate: Chip {
                            required property var modelData

                            kind: "filter"
                            text: String(modelData.flashes)
                            selected: page.pick === modelData.key
                            onClicked: page.pick = modelData.key
                        }

                    }

                }

                LText {
                    topPadding: Theme.dp(6)
                    width: parent.width
                    role: "bodyLarge"
                    color: Theme.subtext
                    wrapMode: Text.Wrap
                    text: I18n.tr("Or do the power lamp and the orange one take turns? How many times?")
                }

                Flow {
                    width: parent.width
                    spacing: Theme.dp(8)

                    Repeater {
                        model: page.table.filter((t) => {
                            return t.alternate;
                        })

                        delegate: Chip {
                            required property var modelData

                            kind: "filter"
                            text: modelData.flashes > 0 ? String(modelData.flashes) : I18n.tr("Another number")
                            selected: page.pick === modelData.key
                            onClicked: page.pick = modelData.key
                        }

                    }

                }

            }

            LText {
                visible: !page.known
                width: parent.width
                role: "titleLarge"
                weight: 600
                wrapMode: Text.Wrap
                text: I18n.tr("Look at the printer: its screen or its lamps say what it needs")
            }

            // ---- each cause: the drawing, what happened, what to do
            Repeater {
                model: page.known ? (page.entry ? page.entry.causes : []) : page.general

                delegate: Rectangle {
                    id: cause

                    required property var modelData
                    readonly property bool narrow: col.width < Theme.dp(560)

                    width: col.width
                    implicitHeight: (cause.narrow ? drawing.height + causeText.implicitHeight + Theme.dp(16) : Math.max(drawing.height, causeText.implicitHeight)) + Theme.dp(40)
                    radius: Theme.shapeXl
                    color: Theme.surfaceContainer

                    Rectangle {
                        id: drawing

                        x: Theme.dp(20)
                        y: Theme.dp(20)
                        width: cause.narrow ? cause.width - Theme.dp(40) : Theme.dp(250)
                        height: Theme.dp(172)
                        radius: Theme.shapeLg
                        color: Theme.surfaceLow

                        PrinterDrawing {
                            anchors.fill: parent
                            anchors.margins: Theme.dp(8)
                            scene: cause.modelData.scene
                            flashes: page.known && page.entry ? page.entry.flashes || 9 : 0
                            alternate: page.known && page.entry ? page.entry.alternate === true : false
                        }

                    }

                    Column {
                        id: causeText

                        x: cause.narrow ? Theme.dp(20) : drawing.x + drawing.width + Theme.dp(20)
                        y: cause.narrow ? drawing.y + drawing.height + Theme.dp(16) : Theme.dp(20)
                        width: cause.width - x - Theme.dp(20)
                        spacing: Theme.dp(10)

                        LText {
                            width: parent.width
                            role: "titleLarge"
                            weight: 600
                            wrapMode: Text.Wrap
                            text: cause.modelData.title
                        }

                        Repeater {
                            model: cause.modelData.steps

                            delegate: Row {
                                required property string modelData
                                required property int index

                                spacing: Theme.dp(10)

                                Rectangle {
                                    width: Theme.dp(24)
                                    height: Theme.dp(24)
                                    radius: Theme.dp(12)
                                    color: Theme.primaryContainer

                                    LText {
                                        anchors.centerIn: parent
                                        role: "labelMedium"
                                        weight: 700
                                        color: Theme.fgPrimaryContainer
                                        text: index + 1
                                    }

                                }

                                LText {
                                    width: causeText.width - Theme.dp(34)
                                    role: "bodyLarge"
                                    wrapMode: Text.Wrap
                                    text: modelData
                                }

                            }

                        }

                        Row {
                            visible: (cause.modelData.code || "") !== ""
                            spacing: Theme.dp(10)

                            LText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "bodyMedium"
                                color: Theme.subtext
                                text: I18n.tr("Canon support code %1").arg(cause.modelData.code || "")
                            }

                            Button {
                                variant: "text"
                                size: "xs"
                                icon: "open_in_new"
                                text: I18n.tr("Canon's guide")
                                onClicked: Qt.openUrlExternally(page.codeLink(cause.modelData.code))
                            }

                        }

                    }

                }

            }

            Button {
                variant: "tonal"
                size: "m"
                icon: "check"
                text: I18n.tr("Done, back to printers")
                onClicked: page.win.go("home")
            }

        }

    }

}
