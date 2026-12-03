import QtQuick
import qs
import qs.lucidui

// a small all-in-one inkjet, drawn in the theme's colours, showing where to
// look. `scene` picks what is open and what glows: "paper" (the rear tray),
// "jam" (a sheet stuck in the slot), "cover" (the front cover to close),
// "cartridge" / "tape" / "ink" (the holder behind the cover), "service" and
// "settings". `flashes` blinks the alarm lamp that many times, then rests;
// `alternate` blinks it against the power lamp instead
Item {
    id: art

    property string scene: "paper"
    property int flashes: 0
    property bool alternate: false
    readonly property bool coverOpen: ["cartridge", "tape", "ink"].indexOf(art.scene) >= 0
    readonly property color body: Theme.surfaceHighest
    readonly property color edge: Theme.outline
    readonly property color glow: Theme.primary
    readonly property color alarm: "#ff9a3c"
    // the drawing's own units, scaled to fit
    readonly property real u: Math.min(art.width / 320, art.height / 220)
    // a beat of the highlight, 0..1
    property real beat: 0
    property int lampStep: 0

    implicitWidth: 320
    implicitHeight: 220

    SequentialAnimation on beat {
        loops: Animation.Infinite
        running: art.visible

        NumberAnimation {
            to: 1
            duration: 700
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            to: 0
            duration: 700
            easing.type: Easing.InOutSine
        }

    }

    // the lamp: on, off, on, off... `flashes` times, then a rest of three steps
    Timer {
        interval: 280
        repeat: true
        running: art.visible && art.flashes > 0
        onTriggered: art.lampStep = (art.lampStep + 1) % (art.flashes * 2 + 4)
    }

    readonly property bool alarmLit: art.flashes > 0 && art.lampStep < art.flashes * 2 && art.lampStep % 2 === 0
    readonly property bool powerLit: art.alternate ? (art.flashes > 0 && art.lampStep < art.flashes * 2 && art.lampStep % 2 === 1) : true

    Item {
        width: 320
        height: 220
        scale: art.u
        transformOrigin: Item.TopLeft
        x: (art.width - 320 * art.u) / 2
        y: (art.height - 220 * art.u) / 2

        // ---- the rear tray: a paper support standing up behind the printer
        Rectangle {
            id: support

            x: 92
            y: 18
            width: 136
            height: 84
            radius: 6
            color: Theme.surfaceHigh
            border.width: art.scene === "paper" ? 3 : 1.5
            border.color: art.scene === "paper" ? Qt.alpha(art.glow, 0.45 + 0.55 * art.beat) : art.edge
            transform: Rotation {
                origin.x: 68
                origin.y: 84
                axis.x: 1
                axis.y: 0
                axis.z: 0
                angle: -18
            }
        }

        // a sheet sliding into it, for "put paper in"
        Rectangle {
            visible: art.scene === "paper" || art.scene === "settings"
            x: 108
            y: art.scene === "paper" ? 4 + 22 * (1 - art.beat) : 22
            width: 104
            height: 76
            radius: 2
            color: "#fbfbf8"
            border.width: 1
            border.color: "#c9cfd2"
            opacity: art.scene === "paper" ? 0.35 + 0.65 * art.beat : 1
        }

        // ---- the body
        Rectangle {
            id: bodyRect

            x: 30
            y: 88
            width: 260
            height: 104
            radius: 18
            color: art.body
            border.width: 1.5
            border.color: art.edge
        }

        // the scanner lid on top
        Rectangle {
            x: 30
            y: 88
            width: 260
            height: 28
            radius: 18
            color: Theme.surfaceHigh
            border.width: 1.5
            border.color: art.edge
        }

        // the buttons and the two lamps, top right
        Row {
            x: 214
            y: 124
            spacing: 8

            Rectangle {
                width: 12
                height: 12
                radius: 6
                color: art.powerLit ? Theme.tertiary : Theme.surfaceHigh
                border.width: 1
                border.color: art.edge
            }

            Rectangle {
                width: 12
                height: 12
                radius: 6
                color: art.alarmLit ? art.alarm : Theme.surfaceHigh
                border.width: 1
                border.color: art.edge
                scale: art.alarmLit ? 1.25 : 1

                Behavior on scale {
                    NumberAnimation {
                        duration: 120
                    }

                }

            }

            Rectangle {
                width: 20
                height: 12
                radius: 6
                color: Theme.surfaceHigh
                border.width: 1
                border.color: art.edge
            }

        }

        // ---- the front cover, shut or folded down
        Rectangle {
            id: cover

            x: 74
            y: 124
            width: 128
            height: 34
            radius: 6
            color: art.coverOpen ? Theme.surfaceContainer : art.body
            border.width: art.scene === "cover" ? 3 : 1.5
            border.color: art.scene === "cover" ? Qt.alpha(art.glow, 0.45 + 0.55 * art.beat) : art.edge
        }

        // the holder behind the cover: two cartridges
        Row {
            visible: art.coverOpen
            x: 104
            y: 128
            spacing: 10

            Repeater {
                model: 2

                delegate: Rectangle {
                    required property int index

                    width: 28
                    height: 26
                    radius: 4
                    color: index === 0 ? "#2b2f31" : "#5f6f9a"
                    border.width: art.scene === "cartridge" || (art.scene === "ink" && index === 1) ? 3 : 1
                    border.color: art.scene === "cartridge" || (art.scene === "ink" && index === 1) ? Qt.alpha(art.glow, 0.45 + 0.55 * art.beat) : art.edge

                    // a drop running out, for "ink"
                    Rectangle {
                        visible: art.scene === "ink" && index === 1
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6 + 8 * art.beat
                        width: 8
                        height: 8
                        radius: 4
                        color: "#00aeef"
                        opacity: 1 - art.beat
                    }

                }

            }

        }

        // orange packing tape left on the holder
        Rectangle {
            visible: art.scene === "tape"
            x: 100
            y: 138
            width: 76
            height: 8
            radius: 2
            rotation: -6
            color: art.alarm
            opacity: 0.55 + 0.45 * art.beat
        }

        // the open cover folded down in front
        Rectangle {
            visible: art.coverOpen
            x: 74
            y: 160
            width: 128
            height: 14
            radius: 5
            color: art.body
            border.width: 1.5
            border.color: art.edge
        }

        // ---- the paper output slot along the front
        Rectangle {
            x: 70
            y: 176
            width: 136
            height: 6
            radius: 3
            color: "#1b2226"
            border.width: art.scene === "jam" ? 2 : 0
            border.color: Qt.alpha(art.glow, 0.45 + 0.55 * art.beat)
        }

        // a sheet stuck half out of it, pulled gently
        Rectangle {
            visible: art.scene === "jam"
            x: 96
            y: 179 + 10 * art.beat
            width: 84
            height: 32
            radius: 2
            color: "#fbfbf8"
            border.width: 1
            border.color: "#c9cfd2"
            rotation: 4

            // the crease
            Rectangle {
                x: 18
                y: 4
                width: 1.5
                height: 24
                rotation: 25
                color: "#b9c0c4"
            }

        }

        // ---- a tool, for what only service can fix
        Rectangle {
            visible: art.scene === "service"
            x: 236
            y: 40
            width: 56
            height: 56
            radius: 28
            color: Theme.errorContainer
            scale: 0.9 + 0.1 * art.beat

            Icon {
                anchors.centerIn: parent
                name: "build"
                size: 30
                color: Theme.fgErrorContainer
            }

        }

        // ---- a window on the screen, for "the settings do not match"
        Rectangle {
            visible: art.scene === "settings"
            x: 228
            y: 30
            width: 72
            height: 52
            radius: 8
            color: Theme.primaryContainer
            border.width: 2
            border.color: Qt.alpha(art.glow, 0.45 + 0.55 * art.beat)

            Icon {
                anchors.centerIn: parent
                name: "tune"
                size: 26
                color: Theme.fgPrimaryContainer
            }

        }

    }

}
