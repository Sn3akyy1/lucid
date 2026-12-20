import QtQuick
import qs

// m3 expressive button group. members sit 2px apart, round at rest; the
// selected one fills and squares off as a checked Button does, and squeezes
// under press
Item {
    id: grp

    // [{ key, label, icon }]
    property var options: []
    property var current: ""
    // "xs" | "s" | "m"
    property string size: "s"
    property bool equalWidth: true
    property bool showCheck: false

    signal picked(var key)

    readonly property int h: grp.size === "xs" ? Theme.dp(30) : (grp.size === "m" ? Theme.dp(48) : Theme.dp(36))
    readonly property int gap: Theme.dp(2)
    // the selected member's corners, a checked Button's
    readonly property real square: grp.size === "m" ? Theme.rad(16) : Theme.rad(12)

    implicitHeight: grp.h
    implicitWidth: {
        var w = 0;
        for (var i = 0; i < rep.count; i++) {
            var it = rep.itemAt(i);
            if (it)
                w += (grp.equalWidth ? grp.widest : it.natural) + (i > 0 ? grp.gap : 0);

        }
        return w;
    }

    // equal widths only while every label fits in one; otherwise each takes what
    // its label needs and the side padding shrinks to share out the rest
    readonly property bool roomy: grp.widest * rep.count + grp.gap * (rep.count - 1) <= row.width + 0.5
    readonly property real squeezedPad: {
        var bare = 0;
        for (var i = 0; i < rep.count; i++) {
            var it = rep.itemAt(i);
            if (it)
                bare += it.natural - Theme.dp(32);

        }
        return Math.max(Theme.dp(8), Math.min(Theme.dp(32), (row.width - grp.gap * (rep.count - 1) - bare) / Math.max(1, rep.count)));
    }

    property real widest: {
        var w = 0;
        for (var i = 0; i < rep.count; i++) {
            var it = rep.itemAt(i);
            if (it)
                w = Math.max(w, it.natural);

        }
        return w;
    }

    Row {
        id: row

        anchors.fill: parent
        spacing: grp.gap

        Repeater {
            id: rep

            model: grp.options

            Item {
                id: seg

                required property var modelData

                readonly property bool on: grp.current === seg.modelData.key
                readonly property real natural: lbl.implicitWidth + (seg.modelData.icon ? Theme.dp(26) : 0) + (grp.showCheck && seg.on ? Theme.dp(22) : 0) + Theme.dp(32)
                readonly property real press: area.pressed ? grp.square * 0.3 : 0

                width: !grp.equalWidth ? seg.natural : (grp.roomy ? (row.width - grp.gap * (rep.count - 1)) / Math.max(1, rep.count) : seg.natural - Theme.dp(32) + grp.squeezedPad)
                height: grp.h

                Rectangle {
                    id: box

                    anchors.fill: parent
                    color: seg.on ? Theme.primary : Theme.surfaceHighest
                    radius: (seg.on ? grp.square : Theme.pill(grp.h)) - seg.press

                    Behavior on radius {
                        NumberAnimation {
                            duration: Theme.durFastSpatial
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Theme.curveDefaultSpatial
                        }

                    }

                    Behavior on color {
                        enabled: !Theme.paletteSwap

                        ColorAnimation {
                            duration: Theme.durDefaultEffects
                        }

                    }

                }

                StateLayer {
                    id: area

                    radius: box.radius
                    tint: seg.on ? Theme.fgPrimary : Theme.text
                    onClicked: grp.picked(seg.modelData.key)
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.dp(6)

                    Icon {
                        visible: (grp.showCheck && seg.on) || !!seg.modelData.icon
                        anchors.verticalCenter: parent.verticalCenter
                        name: grp.showCheck && seg.on ? "check" : (seg.modelData.icon || "")
                        size: grp.size === "m" ? Theme.dp(22) : Theme.dp(18)
                        fill: seg.on ? 1 : 0
                        color: seg.on ? Theme.fgPrimary : Theme.subtext
                    }

                    LText {
                        id: lbl

                        anchors.verticalCenter: parent.verticalCenter
                        // still too narrow at the least padding: the label ends in an ellipsis
                        width: Math.min(implicitWidth, seg.width - (seg.natural - lbl.implicitWidth - Theme.dp(32)) - Theme.dp(12))
                        elide: Text.ElideRight
                        visible: text !== ""
                        text: seg.modelData.label || ""
                        role: "labelLarge"
                        color: seg.on ? Theme.fgPrimary : Theme.subtext
                    }

                }

            }

        }

    }

}
