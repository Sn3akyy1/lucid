import QtQuick
import QtQuick.Shapes

// how much of the day, the week, the month or the year has gone: a wavy bar
// under its name, or a ring with the share in it. worked out by the minute,
// so nothing on it moves more than once a minute
WidgetBase {
    id: pg

    readonly property string style: pg.opts.style || "bar"
    readonly property string span: pg.opts.span || "day"
    readonly property var loc: pg.lock ? pg.lock.locale : null
    readonly property int firstDay: pg.loc ? (pg.loc.firstDayOfWeek % 7) : 1
    // the minute, as a key, so a second's tick changes nothing
    readonly property string minuteKey: {
        var d = pg.lock ? pg.lock.now : new Date();
        return [d.getFullYear(), d.getMonth(), d.getDate(), d.getDay(), d.getHours(), d.getMinutes()].join("-");
    }
    readonly property real share: {
        var p = pg.minuteKey.split("-").map(Number);
        var y = p[0], mo = p[1], day = p[2], dow = p[3];
        var mins = p[4] * 60 + p[5];
        var v = 0;
        if (pg.span === "week") {
            v = (((dow - pg.firstDay + 7) % 7) * 1440 + mins) / (7 * 1440);
        } else if (pg.span === "month") {
            var count = new Date(y, mo + 1, 0).getDate();
            v = ((day - 1) * 1440 + mins) / (count * 1440);
        } else if (pg.span === "year") {
            var start = new Date(y, 0, 1);
            var length = Math.round((new Date(y + 1, 0, 1) - start) / 86400000);
            var doy = Math.round((new Date(y, mo, day) - start) / 86400000);
            v = (doy * 1440 + mins) / (length * 1440);
        } else {
            v = mins / 1440;
        }
        return Math.floor(Math.max(0, Math.min(1, v)) * 1000) / 1000;
    }
    readonly property string title: {
        if (!pg.lock)
            return "";

        if (pg.span === "week")
            return pg.lock.tr("This week");

        if (pg.span === "month")
            return pg.loc ? pg.upper(pg.loc.standaloneMonthName(Number(pg.minuteKey.split("-")[1]), Locale.LongFormat)) : "";

        if (pg.span === "year")
            return pg.minuteKey.split("-")[0];

        return pg.lock.tr("Today");
    }
    readonly property string pctText: Math.floor(pg.share * 100) + "%"

    // a month's name starts a line, whatever case the language keeps it in
    function upper(s) {
        return s.length > 0 ? s.charAt(0).toLocaleUpperCase() + s.slice(1) : s;
    }
    readonly property color fill: pg.tonal ? pg.theme.fgAccentContainer : pg.theme.accent
    readonly property color track: pg.tonal ? pg.theme.alpha(pg.theme.fgAccentContainer, 0.18) : (pg.onCard || pg.carded ? pg.theme.cardHigh : pg.theme.alpha(pg.theme.accentContainer, 0.85))
    readonly property color ink: pg.tonal ? pg.theme.fgAccentContainer : pg.theme.text
    readonly property color sub: pg.tonal ? pg.theme.alpha(pg.theme.fgAccentContainer, 0.7) : pg.theme.subtext

    implicitWidth: pg.style === "ring" ? dial.width : bar.width
    implicitHeight: pg.style === "ring" ? dial.height : bar.height

    // ── bar ─────────────────────────────────────────────────────────────────
    Column {
        id: bar

        readonly property real w: Math.min(pg.avail, pg.kp(280))

        x: pg.xFor(width, pg.width)
        width: bar.w
        visible: pg.style !== "ring"
        spacing: pg.kp(10)

        Item {
            width: bar.w
            height: name.implicitHeight

            Text {
                id: name

                width: Math.min(implicitWidth, bar.w - pct.implicitWidth - pg.kp(12))
                elide: Text.ElideRight
                text: pg.title
                color: pg.ink
                font.family: pg.theme.fontFamily
                font.pixelSize: Math.round(pg.theme.fontTitleMd * pg.k)
                font.variableAxes: pg.theme.axes(Math.round(pg.theme.fontTitleMd * pg.k), 560, 0)
                font.weight: Font.Medium
            }

            Text {
                id: pct

                anchors.right: parent.right
                anchors.baseline: name.baseline
                text: pg.pctText
                color: pg.tonal ? pg.theme.fgAccentContainer : pg.theme.accent
                font.family: pg.theme.fontFamily
                font.pixelSize: Math.round(pg.theme.fontTitleMd * pg.k)
                font.variableAxes: pg.theme.axes(Math.round(pg.theme.fontTitleMd * pg.k), 620, 60)
                font.weight: Font.DemiBold
                font.features: ({
                    "tnum": 1
                })
            }

        }

        // m3 expressive's wavy linear progress, held still: the share waves,
        // the rest is a flat track ending in a stop dot
        Item {
            id: wave

            readonly property real stroke: pg.kp(6)
            readonly property real amp: pg.kp(3)
            readonly property real len: pg.kp(28)
            readonly property real gap: pg.kp(6)
            readonly property real mid: wave.height / 2
            readonly property real end: Math.max(0, (bar.w - wave.stroke) * pg.share)

            width: bar.w
            height: wave.stroke + wave.amp * 2 + 2

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: pg.share > 0.002 ? pg.fill : "transparent"
                    strokeWidth: wave.stroke
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin

                    PathPolyline {
                        path: {
                            var pts = [];
                            var x0 = wave.stroke / 2, x1 = x0 + wave.end;
                            var n = Math.max(2, Math.ceil((x1 - x0) / 2));
                            for (var i = 0; i <= n; i++) {
                                var x = x0 + (x1 - x0) * i / n;
                                // the wave eases in from the start, so the cap sits on the line
                                var a = wave.amp * Math.min(1, (x - x0) / wave.len);
                                pts.push(Qt.point(x, wave.mid + a * Math.sin((x - x0) / wave.len * 2 * Math.PI)));
                            }
                            return pts;
                        }
                    }

                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: pg.share < 0.998 ? pg.track : "transparent"
                    strokeWidth: wave.stroke
                    capStyle: ShapePath.RoundCap
                    startX: Math.min(bar.w - wave.stroke / 2, wave.stroke / 2 + wave.end + (pg.share > 0.002 ? wave.gap + wave.stroke : 0))
                    startY: wave.mid

                    PathLine {
                        x: bar.w - wave.stroke / 2
                        y: wave.mid
                    }

                }

            }

            // the stop indicator, where the span ends
            Rectangle {
                x: bar.w - wave.stroke
                y: wave.mid - height / 2
                width: wave.stroke
                height: wave.stroke
                radius: width / 2
                visible: pg.share < 0.97
                color: pg.fill
            }

        }

    }

    // ── ring ────────────────────────────────────────────────────────────────
    Column {
        id: dial

        x: pg.xFor(width, pg.width)
        visible: pg.style === "ring"
        spacing: pg.kp(10)

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: pg.kp(104)
            height: width

            Ring {
                anchors.fill: parent
                theme: pg.theme
                value: pg.share
                thickness: pg.kp(8)
                color: pg.fill
                trackColor: pg.track
            }

            Text {
                anchors.centerIn: parent
                text: pg.pctText
                color: pg.ink
                font.family: pg.theme.fontFamily
                font.pixelSize: Math.round(pg.theme.fontTitleLg * pg.k)
                font.variableAxes: pg.theme.axes(Math.round(pg.theme.fontTitleLg * pg.k), 600, 60)
                font.weight: Font.DemiBold
                font.features: ({
                    "tnum": 1
                })
            }

        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: pg.title
            color: pg.sub
            font.family: pg.theme.fontFamily
            font.pixelSize: Math.round(pg.theme.fontLabelLg * pg.k)
            font.variableAxes: pg.theme.axes(Math.round(pg.theme.fontLabelLg * pg.k), 500, 0)
            font.weight: Font.Medium
        }

    }

}
