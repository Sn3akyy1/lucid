import QtQuick
import qs
import "parts"

// what is counting: the timer closest to done, else the focus session, else
// the stopwatch, as the bar picks it. a line, or a ring that runs down.
// read to the second, so a running stopwatch redraws the lock once a second
WidgetBase {
    id: tm

    readonly property string style: tm.opts.style || "line"
    readonly property var head: Chrono.headline
    readonly property bool has: !!tm.head
    readonly property bool watch: tm.has && tm.head.kind === "stopwatch"
    readonly property int secs: tm.has ? Math.floor(tm.head.left / 1000) : 0
    readonly property string count: !tm.has ? "0:00" : (tm.watch ? Chrono.clock(tm.secs * 1000, false) : Chrono.countdown(tm.head.left))
    // a countdown runs the ring down; the stopwatch goes round once a minute
    readonly property real share: {
        if (!tm.has)
            return 0;

        if (tm.watch)
            return (tm.secs % 60) / 60;

        return tm.head.total > 0 ? Math.ceil(tm.head.left / 1000) * 1000 / tm.head.total : 0;
    }
    readonly property string what: {
        if (!tm.has)
            return I18n.tr("Timers you start show here");

        var name = tm.head.label || (tm.watch ? I18n.tr("Stopwatch") : I18n.tr("Timer"));
        return tm.head.running ? name : I18n.tr("%1, paused", name);
    }
    readonly property color ink: tm.tonal ? Theme.fgAccentContainer : Theme.text

    hasContent: tm.has || tm.editing
    implicitWidth: tm.style === "ring" ? dial.width : line.width
    implicitHeight: tm.style === "ring" ? dial.height : line.height

    // ── line: the mark, the count, what it is ───────────────────────────────
    Row {
        id: line

        x: tm.xFor(width, tm.width)
        visible: tm.style !== "ring"
        spacing: Theme.dp(12)
        layoutDirection: tm.align === Qt.AlignRight ? Qt.RightToLeft : Qt.LeftToRight
        opacity: tm.has ? 1 : 0.6

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.dp(44)
            height: width
            radius: Theme.shapeLg
            color: tm.tonal ? Theme.alpha(Theme.fgAccentContainer, 0.14) : Theme.accentContainer

            Glyph {
                anchors.centerIn: parent
                name: tm.watch ? "av_timer" : "timer"
                size: Theme.dp(22)
                color: Theme.fgAccentContainer
            }

        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.dp(1)

            Text {
                x: tm.align === Qt.AlignRight ? parent.width - width : 0
                text: tm.count
                color: tm.has && !tm.head.running ? Theme.subtext : tm.ink
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontHeadlineSm
                font.variableAxes: Theme.axes(Theme.fontHeadlineSm, 580, 60)
                font.weight: Font.DemiBold
                font.features: ({
                    "tnum": 1
                })
            }

            Text {
                x: tm.align === Qt.AlignRight ? parent.width - width : 0
                width: Math.min(implicitWidth, Math.max(Theme.dp(120), tm.avail - Theme.dp(56)))
                elide: Text.ElideRight
                text: tm.what
                color: Theme.subtextDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLabelLg
                font.variableAxes: Theme.axes(Theme.fontLabelLg, 480, 0)
            }

        }

    }

    // ── ring: the count inside a ring that runs down ────────────────────────
    Column {
        id: dial

        x: tm.xFor(width, tm.width)
        visible: tm.style === "ring"
        spacing: Theme.dp(10)
        opacity: tm.has ? 1 : 0.6

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.dp(120)
            height: width

            Ring {
                anchors.fill: parent
                theme: tm.theme
                value: tm.share
                thickness: Theme.dp(8)
                color: tm.has && !tm.head.running ? Theme.outline : (tm.tonal ? Theme.fgAccentContainer : Theme.accent)
                trackColor: tm.tonal ? Theme.alpha(Theme.fgAccentContainer, 0.18) : (tm.onCard || tm.carded ? Lockscreen.cardHigh : Theme.alpha(Theme.accentContainer, 0.85))
            }

            Text {
                anchors.centerIn: parent
                text: tm.count
                color: tm.ink
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontTitleLg
                font.variableAxes: Theme.axes(Theme.fontTitleLg, 600, 60)
                font.weight: Font.DemiBold
                font.features: ({
                    "tnum": 1
                })
            }

        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, Math.max(Theme.dp(120), tm.avail))
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tm.what
            color: Theme.subtext
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontLabelLg
            font.variableAxes: Theme.axes(Theme.fontLabelLg, 500, 0)
            font.weight: Font.Medium
        }

    }

}
