import QtQuick
import Quickshell.Io
import qs
import qs.lucidui

// the marker's tray while it is in the hand: pen, highlighter, eraser, a box of
// colours like Paint's with an eyedropper for any other, three widths, undo and
// Done. it floats over the bottom of the desk, clear of the bar
Rectangle {
    id: tools

    required property string screenName
    readonly property var colours: ["#1b1b1b", "#ffffff", "#e53935", "#fb8c00", "#fdd835", "#43a047", "#1e88e5", "#8e24aa"]
    readonly property bool customColour: tools.colours.indexOf(String(Desk.penColor).toLowerCase()) < 0

    width: row.implicitWidth + Theme.dp(24)
    height: Theme.dp(60)
    radius: height / 2
    color: Theme.surfaceContainer
    border.width: 1
    border.color: Theme.outline

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Theme.dp(6)

        Repeater {
            model: [{
                "key": "pen",
                "icon": "ink_pen",
                "tip": I18n.tr("Pen")
            }, {
                "key": "highlighter",
                "icon": "ink_highlighter",
                "tip": I18n.tr("Highlighter")
            }, {
                "key": "eraser",
                "icon": "ink_eraser",
                "tip": I18n.tr("Eraser: click or drag over a stroke")
            }, {
                "key": "rect",
                "icon": "rectangle",
                "tip": I18n.tr("Rectangle, Shift for a square")
            }, {
                "key": "ellipse",
                "icon": "circle",
                "tip": I18n.tr("Ellipse, Shift for a circle")
            }, {
                "key": "arrow",
                "icon": "arrow_outward",
                "tip": I18n.tr("Arrow, Shift to keep it straight")
            }, {
                "key": "line",
                "icon": "horizontal_rule",
                "tip": I18n.tr("Line, Shift to keep it straight")
            }]

            IconButton {
                required property var modelData

                anchors.verticalCenter: parent.verticalCenter
                checkable: true
                checked: Desk.tool === modelData.key
                icon: modelData.icon
                tooltip: modelData.tip
                onClicked: Desk.tool = modelData.key
            }

        }

        Rule {
        }

        Repeater {
            model: tools.colours

            Swatch {
                required property string modelData

                colour: modelData
                onPicked: Desk.penColor = modelData
            }

        }

        // the colour the eyedropper last brought back, while it is not one of the box's
        Swatch {
            visible: tools.customColour
            colour: String(Desk.penColor)
        }

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            icon: "colorize"
            tooltip: I18n.tr("Pick a colour from the screen")
            disabled: dropper.running
            onClicked: dropper.running = true
        }

        Rule {
        }

        Repeater {
            model: [2, 4, 8]

            Item {
                id: sizeOpt

                required property int modelData

                anchors.verticalCenter: parent.verticalCenter
                width: Theme.dp(30)
                height: Theme.dp(36)

                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.dp(26)
                    height: width
                    radius: width / 2
                    color: Desk.penSize === sizeOpt.modelData ? Theme.secondaryContainer : "transparent"
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.dp(sizeOpt.modelData + 2)
                    height: width
                    radius: width / 2
                    color: Theme.text
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Desk.penSize = sizeOpt.modelData
                }

            }

        }

        Rule {
        }

        // how much of the scratchpad's dim and blur to lift, to see what is underneath
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "visibility"
            size: Theme.dp(20)
            color: Theme.subtext
        }

        Slider {
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.dp(96)
            height: Theme.dp(36)
            showValue: false
            value: Desk.seeThrough
            onMoved: (v) => {
                return Desk.seeThrough = v;
            }
            onReleased: (v) => {
                Desk.seeThrough = v;
                Desk.relatchFocused();
            }
        }

        Rule {
        }

        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            icon: "undo"
            tooltip: I18n.tr("Undo")
            disabled: !Desk.canUndoInk(tools.screenName)
            onClicked: Desk.undoInk(tools.screenName)
        }

        Button {
            anchors.verticalCenter: parent.verticalCenter
            icon: "check"
            text: I18n.tr("Done")
            onClicked: Desk.drawingOn = ""
        }

    }

    // no -q: in hyprpicker it silences the colour itself too
    Process {
        id: dropper

        command: ["hyprpicker", "-f", "hex", "-b", "-l"]

        stdout: StdioCollector {
            onStreamFinished: {
                const hex = this.text.trim().toLowerCase();
                if (/^#[0-9a-f]{6}$/.test(hex))
                    Desk.penColor = hex;

            }
        }

    }

    component Rule: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: Theme.dp(28)
        color: Theme.outline
    }

    component Swatch: Item {
        id: sw

        property string colour: "#000000"
        readonly property bool current: String(Desk.penColor).toLowerCase() === sw.colour.toLowerCase()

        signal picked()

        anchors.verticalCenter: parent.verticalCenter
        width: Theme.dp(30)
        height: Theme.dp(36)

        Rectangle {
            anchors.centerIn: parent
            width: Theme.dp(28)
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Theme.dp(2)
            border.color: sw.current ? Theme.text : "transparent"
        }

        Rectangle {
            anchors.centerIn: parent
            width: Theme.dp(20)
            height: width
            radius: width / 2
            color: sw.colour
            border.width: 1
            border.color: Theme.outlineStrong
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: sw.picked()
        }

    }

}
