import QtQuick

// this month as a grid, or this week as a strip, with today on a shape of
// its own. the week starts where the lock's language starts it
WidgetBase {
    id: cal

    readonly property string style: cal.opts.style || "month"
    readonly property var loc: cal.lock ? cal.lock.locale : null
    // changes once a day, so the grid is worked out once a day
    readonly property string dayKey: {
        var d = cal.lock ? cal.lock.now : new Date();
        return d.getFullYear() + "-" + d.getMonth() + "-" + d.getDate();
    }
    readonly property var today: {
        var p = cal.dayKey.split("-");
        return new Date(Number(p[0]), Number(p[1]), Number(p[2]));
    }
    // 0 sunday .. 6 saturday, as the locale counts
    readonly property int firstDay: cal.loc ? (cal.loc.firstDayOfWeek % 7) : 1
    readonly property real cell: cal.kp(cal.style === "week" ? 44 : 40)
    readonly property real gap: cal.kp(cal.style === "week" ? 6 : 4)
    readonly property color ink: cal.tonal ? cal.theme.fgAccentContainer : cal.theme.text
    readonly property color dim: cal.tonal ? cal.theme.alpha(cal.theme.fgAccentContainer, 0.6) : cal.theme.subtext
    readonly property color faint: cal.tonal ? cal.theme.alpha(cal.theme.fgAccentContainer, 0.42) : cal.theme.subtextDim
    // the narrow names, in the week's order
    readonly property var dayNames: {
        var out = [];
        for (var i = 0; i < 7; i++)
            out.push(cal.loc ? cal.loc.dayName((cal.firstDay + i) % 7, Locale.NarrowFormat) : "");
        return out;
    }
    // the month's days, padded to whole weeks: 0 for a blank
    readonly property var monthDays: {
        var t = cal.today;
        var first = new Date(t.getFullYear(), t.getMonth(), 1);
        var count = new Date(t.getFullYear(), t.getMonth() + 1, 0).getDate();
        var lead = (first.getDay() - cal.firstDay + 7) % 7;
        var out = [];
        for (var i = 0; i < lead; i++)
            out.push(0);
        for (var d = 1; d <= count; d++)
            out.push(d);
        while (out.length % 7 !== 0)
            out.push(0);
        return out;
    }
    // the seven dates of this week
    readonly property var weekDays: {
        var t = cal.today;
        var back = (t.getDay() - cal.firstDay + 7) % 7;
        var out = [];
        for (var i = 0; i < 7; i++)
            out.push(new Date(t.getFullYear(), t.getMonth(), t.getDate() - back + i));
        return out;
    }
    readonly property real gridW: cal.cell * 7 + cal.gap * 6

    // a month's name starts a line, whatever case the language keeps it in
    function upper(s) {
        return s.length > 0 ? s.charAt(0).toLocaleUpperCase() + s.slice(1) : s;
    }

    implicitWidth: cal.style === "week" ? week.width : month.width
    implicitHeight: cal.style === "week" ? week.height : month.height

    // ── month: the name, the weekdays, the grid ─────────────────────────────
    Column {
        id: month

        x: cal.xFor(width, cal.width)
        width: cal.gridW
        visible: cal.style !== "week"
        spacing: cal.kp(8)

        Item {
            width: month.width
            height: monthName.implicitHeight

            Text {
                id: monthName

                x: cal.cell * 0.18
                text: cal.loc ? cal.upper(cal.loc.standaloneMonthName(cal.today.getMonth(), Locale.LongFormat)) : ""
                color: cal.tonal ? cal.theme.fgAccentContainer : cal.theme.accent
                font.family: cal.theme.fontFamily
                font.pixelSize: Math.round(cal.theme.fontTitleLg * cal.k)
                font.variableAxes: cal.theme.axes(Math.round(cal.theme.fontTitleLg * cal.k), 600, 40)
                font.weight: Font.DemiBold
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: cal.cell * 0.18
                anchors.baseline: monthName.baseline
                text: String(cal.today.getFullYear())
                color: cal.dim
                font.family: cal.theme.fontFamily
                font.pixelSize: Math.round(cal.theme.fontLabelLg * cal.k)
                font.variableAxes: cal.theme.axes(Math.round(cal.theme.fontLabelLg * cal.k), 500, 0)
                font.weight: Font.Medium
            }

        }

        Grid {
            columns: 7
            columnSpacing: cal.gap
            rowSpacing: cal.gap

            Repeater {
                model: cal.dayNames

                Text {
                    required property string modelData

                    width: cal.cell
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: cal.faint
                    font.family: cal.theme.fontFamily
                    font.pixelSize: Math.round(cal.theme.fontLabelLg * cal.k)
                    font.variableAxes: cal.theme.axes(Math.round(cal.theme.fontLabelLg * cal.k), 560, 0)
                    font.weight: Font.DemiBold
                }

            }

            Repeater {
                model: cal.style === "week" ? [] : cal.monthDays

                Item {
                    id: day

                    required property int modelData
                    readonly property bool isToday: day.modelData === cal.today.getDate()
                    readonly property bool past: day.modelData > 0 && day.modelData < cal.today.getDate()

                    width: cal.cell
                    height: cal.cell

                    // today, on a cookie that is turned a little each day
                    Blob {
                        anchors.fill: parent
                        visible: day.isToday
                        shape: "cookie9"
                        spin: cal.today.getDate() * 7
                        color: cal.tonal ? cal.theme.fgAccentContainer : cal.theme.accent
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: day.modelData > 0
                        text: day.modelData
                        color: day.isToday ? (cal.tonal ? cal.theme.accentContainer : cal.theme.fgAccent) : (day.past ? cal.dim : cal.ink)
                        font.family: cal.theme.fontFamily
                        font.pixelSize: Math.round(cal.theme.fontBodyLg * cal.k)
                        font.variableAxes: cal.theme.axes(Math.round(cal.theme.fontBodyLg * cal.k), day.isToday ? 640 : 480, 0)
                        font.weight: day.isToday ? Font.Bold : Font.Normal
                        font.features: ({
                            "tnum": 1
                        })
                    }

                }

            }

        }

    }

    // ── week: seven days in a strip, today on a tall pill ───────────────────
    Row {
        id: week

        x: cal.xFor(width, cal.width)
        visible: cal.style === "week"
        spacing: cal.gap

        Repeater {
            model: cal.style === "week" ? 7 : 0

            Item {
                id: wd

                required property int index
                readonly property var date: cal.weekDays[wd.index]
                readonly property bool isToday: wd.date.getDate() === cal.today.getDate() && wd.date.getMonth() === cal.today.getMonth()
                readonly property bool past: wd.date < cal.today

                width: cal.cell
                height: Math.round(cal.cell * 1.7)

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    visible: wd.isToday
                    color: cal.tonal ? cal.theme.fgAccentContainer : cal.theme.accent
                }

                Column {
                    anchors.centerIn: parent
                    spacing: cal.kp(4)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: cal.dayNames[wd.index] || ""
                        color: wd.isToday ? cal.theme.alpha(cal.tonal ? cal.theme.accentContainer : cal.theme.fgAccent, 0.8) : cal.faint
                        font.family: cal.theme.fontFamily
                        font.pixelSize: Math.round(cal.theme.fontLabelMd * cal.k)
                        font.variableAxes: cal.theme.axes(Math.round(cal.theme.fontLabelMd * cal.k), 560, 0)
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: wd.date.getDate()
                        color: wd.isToday ? (cal.tonal ? cal.theme.accentContainer : cal.theme.fgAccent) : (wd.past ? cal.dim : cal.ink)
                        font.family: cal.theme.fontFamily
                        font.pixelSize: Math.round(cal.theme.fontTitleMd * cal.k)
                        font.variableAxes: cal.theme.axes(Math.round(cal.theme.fontTitleMd * cal.k), wd.isToday ? 640 : 480, 0)
                        font.weight: wd.isToday ? Font.Bold : Font.Medium
                        font.features: ({
                            "tnum": 1
                        })
                    }

                }

            }

        }

    }

}
