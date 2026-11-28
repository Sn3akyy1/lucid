import QtQuick
import qs
import qs.lucidui
import "../lucidlock/parts"

// the line under the date: the sky, the battery, the next alarm, a quiet bell
Row {
    id: line

    property var tokens: null
    readonly property bool weatherOn: Lockscreen.weather.ok
    readonly property bool hasBattery: Lockscreen.hasBattery
    readonly property int percent: Lockscreen.batteryPercent
    readonly property string batteryGlyph: Lockscreen.batteryGlyph
    readonly property bool charging: Lockscreen.charging
    readonly property bool low: Lockscreen.batteryLow
    readonly property bool batteryOn: line.hasBattery
    readonly property var alarm: Alarms.next
    // within the day, or it is not news yet
    readonly property bool alarmOn: {
        void Aod.tick;
        return !!line.alarm && line.alarm.at - Loc.nowMs() < 86400000;
    }
    readonly property bool quietOn: Notifs.dnd
    readonly property int px: line.tokens.fontBodyLg
    readonly property real glyph: Math.round(line.px * 1.2)
    readonly property bool any: line.weatherOn || line.batteryOn || line.alarmOn || line.quietOn

    spacing: Theme.dp(22)

    Row {
        visible: line.weatherOn
        spacing: Theme.dp(7)

        WeatherGlyph {
            anchors.verticalCenter: parent.verticalCenter
            kind: Lockscreen.weather.kind || "clear"
            size: line.glyph
            tint: line.tokens.accent
            cloudColor: line.tokens.subtext
            animate: false
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Lockscreen.weather.temp || ""
            color: line.tokens.subtext
            font.family: line.tokens.fontFamily
            font.pixelSize: line.px
            font.variableAxes: line.tokens.axes(line.px, 480, 0)
        }

    }

    Row {
        visible: line.batteryOn
        spacing: Theme.dp(5)

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: line.batteryGlyph
            size: line.glyph
            fill: 1
            animateFill: false
            animateColor: false
            color: line.low ? line.tokens.error : (line.charging ? line.tokens.accent : line.tokens.subtext)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: line.percent + "%"
            color: line.low ? line.tokens.error : line.tokens.subtext
            font.family: line.tokens.fontFamily
            font.pixelSize: line.px
            font.variableAxes: line.tokens.axes(line.px, 480, 0)
            font.features: ({
                "tnum": 1
            })
        }

    }

    Row {
        visible: line.alarmOn
        spacing: Theme.dp(6)

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "alarm"
            size: line.glyph
            animateFill: false
            animateColor: false
            color: line.tokens.subtext
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: line.alarm ? Alarms.timeText(line.alarm.alarm) : ""
            color: line.tokens.subtext
            font.family: line.tokens.fontFamily
            font.pixelSize: line.px
            font.variableAxes: line.tokens.axes(line.px, 480, 0)
        }

    }

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        visible: line.quietOn
        name: "do_not_disturb_on"
        size: line.glyph
        animateFill: false
        animateColor: false
        color: line.tokens.subtext
    }

}
