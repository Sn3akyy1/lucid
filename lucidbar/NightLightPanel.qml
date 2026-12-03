import QtQuick
import qs

// the night light sub-view: how warm, and when it comes on by itself
Item {
    id: root

    signal settingsRequested()

    // roughly the colour of a light at k kelvin, for painting the track
    function kelvinColor(k) {
        const t = k / 100;
        let r = 255;
        let g = 0;
        let b = 255;
        if (t <= 66) {
            g = 99.4708025861 * Math.log(t) - 161.1195681661;
            b = t <= 19 ? 0 : 138.5177312231 * Math.log(t - 10) - 305.0447927307;
        } else {
            r = 329.698727446 * Math.pow(t - 60, -0.1332047592);
            g = 288.1221695283 * Math.pow(t - 60, -0.0755148492);
        }
        const c = (v) => {
            return Math.max(0, Math.min(255, v)) / 255;
        };
        return Qt.rgba(c(r), c(g), c(b), 1);
    }

    readonly property var schedules: [{
        "key": "off",
        "name": I18n.tr("By hand"),
        "desc": I18n.tr("Only when you turn it on")
    }, {
        "key": "sun",
        "name": I18n.tr("Sunset to sunrise"),
        "desc": NightLight.sun.polar ? I18n.tr("No sunset where you are today, so 9 pm to 7 am") : I18n.tr("%1 to %2", NightLight.clock(NightLight.sun.set), NightLight.clock(NightLight.sun.rise)) + (Loc.place !== "" ? I18n.tr(" in %1", Loc.place) : "")
    }, {
        "key": "custom",
        "name": I18n.tr("Set hours"),
        "desc": I18n.tr("%1 to %2", NightLight.clock(Prefs.nightLightFrom), NightLight.clock(Prefs.nightLightTo))
    }]

    implicitHeight: col.implicitHeight

    Column {
        id: col

        width: root.width
        spacing: Theme.dp(12)

        Text {
            width: col.width
            leftPadding: Theme.dp(4)
            rightPadding: Theme.dp(4)
            text: NightLight.available ? NightLight.status + (NightLight.active ? I18n.tr("  ·  %1 K", NightLight.temperature) : "") : I18n.tr("hyprsunset is not installed, so the screen can't be warmed.")
            color: NightLight.available ? (NightLight.active ? Theme.accent : Theme.subtext) : Theme.warning
            font.family: Theme.fontFamily
            font.bold: true
            font.pixelSize: Theme.fs(11)
            wrapMode: Text.WordWrap
        }

        // cooler to the left, warmer to the right, as the labels under it say
        Item {
            id: warmth

            readonly property real pos: (NightLight.maxTemp - NightLight.temperature) / (NightLight.maxTemp - NightLight.minTemp)

            function setAt(px) {
                const f = Math.max(0, Math.min(1, px / warmth.width));
                const k = NightLight.maxTemp - f * (NightLight.maxTemp - NightLight.minTemp);
                Prefs.nightLightTemp = Math.round(k / 100) * 100;
            }

            width: col.width
            height: Theme.dp(34)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Theme.dp(14)
                radius: Theme.dp(7)
                opacity: NightLight.active ? 1 : 0.55

                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: root.kelvinColor(NightLight.maxTemp)
                    }

                    GradientStop {
                        position: 1
                        color: root.kelvinColor(NightLight.minTemp)
                    }

                }

            }

            Rectangle {
                x: Math.max(0, Math.min(warmth.width - width, warmth.pos * warmth.width - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.dp(6)
                height: Theme.dp(28)
                radius: Theme.dp(3)
                color: Theme.text
                border.width: 2
                border.color: Theme.bgOpaque
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                onPressed: (mouse) => {
                    return warmth.setAt(mouse.x);
                }
                onPositionChanged: (mouse) => {
                    if (pressed)
                        warmth.setAt(mouse.x);

                }

                HeldPointer {
                    held: parent.pressed
                    cursor: Qt.PointingHandCursor
                }

            }

        }

        Item {
            width: col.width
            height: Theme.dp(14)

            Text {
                anchors.left: parent.left
                anchors.leftMargin: Theme.dp(4)
                text: I18n.tr("Cooler")
                color: Theme.subtextDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fs(10)
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: Theme.dp(4)
                text: I18n.tr("Warmer")
                color: Theme.subtextDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fs(10)
            }

        }

        Column {
            width: col.width
            spacing: Theme.dp(4)

            Repeater {
                model: root.schedules

                Rectangle {
                    id: option

                    required property var modelData
                    readonly property bool selected: Prefs.nightLightSchedule === option.modelData.key

                    width: col.width
                    height: Theme.dp(46)
                    radius: Theme.rad(12)
                    color: option.selected ? Theme.withBlur(Theme.bgActive) : (optionArea.containsMouse ? Theme.withBlur(Theme.bgHover) : "transparent")

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: Theme.dp(12)
                        anchors.right: radio.left
                        anchors.rightMargin: Theme.dp(10)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            width: parent.width
                            text: option.modelData.name
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.bold: true
                            font.pixelSize: Theme.fs(12)
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: option.modelData.desc
                            color: option.selected ? Theme.accent : Theme.subtext
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fs(10)
                            elide: Text.ElideRight
                        }

                    }

                    Rectangle {
                        id: radio

                        anchors.right: parent.right
                        anchors.rightMargin: Theme.dp(12)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.dp(18)
                        height: Theme.dp(18)
                        radius: Theme.dp(9)
                        color: "transparent"
                        border.width: 2
                        border.color: option.selected ? Theme.accent : Theme.outlineStrong

                        Rectangle {
                            anchors.centerIn: parent
                            width: Theme.dp(8)
                            height: Theme.dp(8)
                            radius: Theme.dp(4)
                            color: Theme.accent
                            scale: option.selected ? 1 : 0

                            Behavior on scale {
                                NumberAnimation {
                                    duration: Theme.barMs(180)
                                    easing.type: Easing.OutBack
                                }

                            }

                        }

                    }

                    MouseArea {
                        id: optionArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Prefs.nightLightSchedule = option.modelData.key
                    }

                    Behavior on color {
                        enabled: !Theme.paletteSwap

                        ColorAnimation {
                            duration: Theme.barMs(150)
                        }

                    }

                }

            }

        }

        Text {
            width: col.width
            leftPadding: Theme.dp(4)
            rightPadding: Theme.dp(4)
            text: I18n.tr("Hours and more in Settings")
            color: settingsArea.containsMouse ? Theme.accent : Theme.subtext
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fs(10)
            font.underline: settingsArea.containsMouse

            MouseArea {
                id: settingsArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.settingsRequested()
            }

        }

    }

}
