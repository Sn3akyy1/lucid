import QtQuick
import qs
import qs.lucidui

SettingCard {
    id: card

    required property var dev
    property real drift: 0
    property real driftAt: 0

    readonly property var mpris: card.dev.mpris
    readonly property bool playing: !!(card.mpris && card.mpris.playing)
    readonly property int length: card.mpris ? card.mpris.length : 0
    readonly property int position: Math.max(0, Math.min(card.length, (card.mpris ? card.mpris.position : 0) + card.drift))
    readonly property string nowPlaying: {
        if (!card.mpris || card.mpris.title === "")
            return I18n.tr("Nothing playing");

        return card.mpris.title;
    }

    function clock(ms) {
        if (ms <= 0)
            return "0:00";

        const total = Math.round(ms / 1000);
        const m = Math.floor(total / 60);
        return m + ":" + String(total % 60).padStart(2, "0");
    }

    title: I18n.tr("PLAYING ON THE PHONE")

    // the phone only reports position when something moves it, so run the clock here
    Timer {
        interval: 1000
        repeat: true
        running: card.playing && card.length > 0
        onTriggered: card.drift += 1000
    }

    Connections {
        function onDevChanged() {
            card.drift = 0;
        }

        target: card
    }

    SettingRow {
        title: card.nowPlaying
        description: {
            if (!card.mpris)
                return "";

            const bits = [];
            if (card.mpris.artist !== "")
                bits.push(card.mpris.artist);

            if (card.mpris.album !== "" && card.mpris.album !== card.mpris.artist)
                bits.push(card.mpris.album);

            return bits.join("  ·  ");
        }
        stacked: true
        showDivider: false

        Column {
            width: parent.width
            spacing: Theme.dp(14)

            Row {
                width: parent.width
                spacing: Theme.dp(12)
                visible: card.length > 0

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.clock(card.position)
                    color: Theme.subtext
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontLabel
                    font.variableAxes: Theme.axes(Theme.fontLabel, 420, 0)
                }

                M3Slider {
                    width: parent.width - Theme.dp(130)
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: !!(card.mpris && card.mpris.canSeek)
                    showReadout: false
                    from: 0
                    to: Math.max(1, card.length)
                    value: card.position
                    onMoved: (v) => {
                        card.drift = 0;
                        KdeConnect.mpris(card.dev.id, "position", "", Math.round(v));
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.clock(card.length)
                    color: Theme.subtext
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontLabel
                    font.variableAxes: Theme.axes(Theme.fontLabel, 420, 0)
                }

            }

            Row {
                spacing: Theme.dp(10)

                TransportButton {
                    kind: "prev"
                    onPressed: KdeConnect.mpris(card.dev.id, "Previous")
                }

                PlayButton {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.dp(48)
                    height: Theme.dp(48)
                    playing: card.playing
                    color: Theme.accent
                    glyphColor: Theme.fgAccent
                    glyphSize: Theme.dp(22)
                    onClicked: KdeConnect.mpris(card.dev.id, "PlayPause")
                }

                TransportButton {
                    kind: "next"
                    onPressed: KdeConnect.mpris(card.dev.id, "Next")
                }

                Item {
                    width: Theme.dp(10)
                    height: 1
                }

                M3Slider {
                    width: Theme.dp(190)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!(card.mpris && card.mpris.volume >= 0)
                    from: 0
                    to: 100
                    stepSize: 1
                    suffix: "%"
                    value: card.mpris ? card.mpris.volume : 0
                    onMoved: (v) => {
                        return KdeConnect.mpris(card.dev.id, "volume", "", Math.round(v));
                    }
                }

            }

            Row {
                spacing: Theme.dp(8)
                visible: !!(card.mpris && card.mpris.players.length > 1)

                Repeater {
                    model: card.mpris ? card.mpris.players : []

                    Rectangle {
                        id: chip

                        required property string modelData

                        readonly property bool selected: card.mpris && card.mpris.player === chip.modelData

                        width: chipText.implicitWidth + Theme.dp(24)
                        height: Theme.dp(30)
                        radius: Theme.dp(15)
                        color: chip.selected ? Theme.accentContainer : (chipArea.containsMouse ? Theme.bgHover : Theme.bgSunken)

                        Behavior on color {
                            enabled: !Theme.paletteSwap

                            ColorAnimation {
                                duration: Theme.durQuick
                            }

                        }

                        Text {
                            id: chipText

                            anchors.centerIn: parent
                            text: chip.modelData
                            color: chip.selected ? Theme.fgAccentContainer : Theme.subtext
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontLabel
                            font.variableAxes: Theme.axes(Theme.fontLabel, (chip.selected) ? 640 : 420, 0)
                            font.bold: chip.selected
                        }

                        MouseArea {
                            id: chipArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: KdeConnect.mpris(card.dev.id, "player", chip.modelData)
                        }

                    }

                }

            }

        }

    }

    component TransportButton: Rectangle {
        id: btn

        property string kind: "play"
        property bool primary: false

        signal pressed()

        width: btn.primary ? Theme.dp(48) : Theme.dp(40)
        height: btn.primary ? Theme.dp(48) : Theme.dp(40)
        radius: width / 2
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: btn.primary ? (btnArea.containsMouse ? Theme.accentHover : Theme.accent) : (btnArea.containsMouse ? Theme.bgHover : Theme.bgSunken)
        scale: btnArea.pressed ? 0.94 : 1

        Behavior on color {
            enabled: !Theme.paletteSwap

            ColorAnimation {
                duration: Theme.durQuick
            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durQuick
                easing.type: Theme.easeStandard
            }

        }

        Icon {
            anchors.centerIn: parent
            name: {
                switch (btn.kind) {
                case "play":
                    return "play_arrow";
                case "pause":
                    return "pause";
                case "next":
                    return "skip_next";
                default:
                    return "skip_previous";
                }
            }
            size: Theme.dp(22)
            fill: 1
            color: btn.primary ? Theme.fgAccent : Theme.text
        }

        MouseArea {
            id: btnArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.pressed()
        }

    }

}
