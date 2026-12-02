import QtQuick

// how much charge is left: a ring with the level in it, or a meter with the
// level and what the battery is doing. a machine with no battery shows none
WidgetBase {
    id: bat

    readonly property string style: bat.opts.style || "ring"
    readonly property bool has: !!bat.lock && bat.lock.hasBattery === true
    readonly property int pct: bat.has ? Math.max(0, Math.min(100, bat.lock.batteryPercent)) : 0
    readonly property bool charging: bat.has && bat.lock.charging === true
    readonly property bool low: bat.has && bat.lock.batteryLow === true
    readonly property string glyph: {
        if (bat.charging)
            return "battery_charging_full";

        var steps = ["battery_0_bar", "battery_1_bar", "battery_2_bar", "battery_3_bar", "battery_4_bar", "battery_5_bar", "battery_6_bar", "battery_full"];
        return steps[Math.max(0, Math.min(7, Math.floor(bat.pct / 100 * 8)))];
    }
    readonly property string stateText: {
        if (!bat.lock)
            return "";

        if (!bat.has)
            return bat.lock.tr("No battery");

        if (bat.charging)
            return bat.pct >= 100 ? bat.lock.tr("Charged") : bat.lock.tr("Charging");

        return bat.low ? bat.lock.tr("Battery low") : bat.lock.tr("On battery");
    }
    readonly property color fill: bat.low ? bat.theme.error : (bat.tonal ? bat.theme.fgAccentContainer : bat.theme.accent)
    readonly property color track: bat.tonal ? bat.theme.alpha(bat.theme.fgAccentContainer, 0.18) : (bat.onCard || bat.carded ? bat.theme.cardHigh : bat.theme.alpha(bat.theme.accentContainer, 0.85))
    readonly property color ink: bat.tonal ? bat.theme.fgAccentContainer : bat.theme.text
    readonly property color sub: bat.tonal ? bat.theme.alpha(bat.theme.fgAccentContainer, 0.7) : bat.theme.subtext

    // the editor shows where it would go on a machine without one
    hasContent: bat.has || bat.editing
    implicitWidth: bat.style === "bar" ? meter.width : dial.width
    implicitHeight: bat.style === "bar" ? meter.height : dial.height

    // ── ring ────────────────────────────────────────────────────────────────
    Column {
        id: dial

        x: bat.xFor(width, bat.width)
        visible: bat.style !== "bar"
        spacing: bat.kp(10)

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: bat.kp(104)
            height: width

            Ring {
                anchors.fill: parent
                theme: bat.theme
                value: bat.pct / 100
                thickness: bat.kp(8)
                color: bat.fill
                trackColor: bat.track
            }

            Column {
                anchors.centerIn: parent
                spacing: bat.kp(1)

                Glyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: bat.glyph
                    size: bat.kp(20)
                    color: bat.low ? bat.theme.error : (bat.tonal ? bat.theme.fgAccentContainer : bat.theme.accent)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: bat.has ? bat.pct + "%" : "–"
                    color: bat.ink
                    font.family: bat.theme.fontFamily
                    font.pixelSize: Math.round(bat.theme.fontTitleLg * bat.k)
                    font.variableAxes: bat.theme.axes(Math.round(bat.theme.fontTitleLg * bat.k), 600, 60)
                    font.weight: Font.DemiBold
                    font.features: ({
                        "tnum": 1
                    })
                }

            }

        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: bat.stateText
            color: bat.sub
            font.family: bat.theme.fontFamily
            font.pixelSize: Math.round(bat.theme.fontLabelLg * bat.k)
            font.variableAxes: bat.theme.axes(Math.round(bat.theme.fontLabelLg * bat.k), 500, 0)
            font.weight: Font.Medium
        }

    }

    // ── bar: the level, what it is doing, and a meter under them ────────────
    Column {
        id: meter

        readonly property real w: Math.min(bat.avail, bat.kp(260))

        x: bat.xFor(width, bat.width)
        width: meter.w
        visible: bat.style === "bar"
        spacing: bat.kp(10)

        Item {
            width: meter.w
            height: Math.max(level.implicitHeight, bat.kp(28))

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: bat.kp(8)

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    name: bat.glyph
                    size: bat.kp(24)
                    color: bat.low ? bat.theme.error : (bat.tonal ? bat.theme.fgAccentContainer : bat.theme.accent)
                }

                Text {
                    id: level

                    anchors.verticalCenter: parent.verticalCenter
                    text: bat.has ? bat.pct + "%" : "–"
                    color: bat.ink
                    font.family: bat.theme.fontFamily
                    font.pixelSize: Math.round(bat.theme.fontHeadlineSm * bat.k)
                    font.variableAxes: bat.theme.axes(Math.round(bat.theme.fontHeadlineSm * bat.k), 580, 60)
                    font.weight: Font.DemiBold
                    font.features: ({
                        "tnum": 1
                    })
                }

            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: bat.stateText
                color: bat.sub
                font.family: bat.theme.fontFamily
                font.pixelSize: Math.round(bat.theme.fontLabelLg * bat.k)
                font.variableAxes: bat.theme.axes(Math.round(bat.theme.fontLabelLg * bat.k), 500, 0)
                font.weight: Font.Medium
            }

        }

        // m3's linear meter: the level, a gap, the rest of the track
        Item {
            id: track

            readonly property real h: bat.kp(12)
            readonly property real g: bat.kp(4)
            readonly property real fillW: bat.pct <= 0 ? 0 : Math.max(track.h, (meter.w - track.g) * bat.pct / 100)

            width: meter.w
            height: track.h

            Rectangle {
                width: track.fillW
                height: track.h
                radius: track.h / 2
                visible: track.fillW > 0
                color: bat.fill
            }

            Rectangle {
                x: track.fillW > 0 ? track.fillW + track.g : 0
                width: Math.max(0, meter.w - x)
                height: track.h
                radius: track.h / 2
                visible: bat.pct < 100
                color: bat.track
            }

        }

    }

}
