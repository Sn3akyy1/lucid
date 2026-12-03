import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.lucidui

PanelWindow {
    id: toastWindow

    property bool shown: false
    property string iconPath: ""
    // a single character a script sent in place of an icon
    property string iconGlyph: ""
    property string label: ""
    // a quieter second part, after the label
    property string detail: ""
    property bool warn: false
    property color swatch: "transparent"
    property bool hasSwatch: false

    // 1 while the whole pill is the accent fill, 0 once it has drawn back into the icon's disc
    property real flash: 0
    // a warning shakes once it lands; 1 is at rest
    property real shakePhase: 1
    readonly property real shakeX: toastWindow.shakePhase >= 1 ? 0 : Theme.dp(7) * Math.sin(toastWindow.shakePhase * Math.PI * 6) * (1 - toastWindow.shakePhase)

    // m3 snackbar metrics: 48dp container, the icon in a 32dp disc 8dp in from the edge
    readonly property int pillHeight: Theme.dp(48)
    readonly property int discSize: Theme.dp(32)
    readonly property int discInset: Math.round((toastWindow.pillHeight - toastWindow.discSize) / 2)
    readonly property int pillPad: Theme.dp(18)
    readonly property int iconGap: Theme.dp(12)
    readonly property int glyphSize: Theme.dp(20)
    readonly property int labelMax: Theme.dp(340)
    readonly property int detailMax: Theme.dp(260)
    // how long the pill stays filled before it draws back, on top of its entrance
    readonly property int flashHoldMs: 650

    // system events wait their turn here instead of cutting each other off
    property var queue: []
    // how many may wait; a burst past it sheds the oldest plain entry
    property int queueCap: 8
    // what is on screen, so a newer event of the same kind updates it in place
    property string currentKey: ""

    // named icons so a caller (or a shell script over ipc) need not pass svg
    readonly property var icons: ({
        "copy": "content_copy",
        "check": "check_circle",
        "alert": "warning",
        "info": "info",
        "text": "text_fields",
        "game": "sports_esports",
        "camera": "photo_camera"
    })
    // the same surface as the osd and the panels, so it follows the mode like they do
    readonly property color warnTone: Theme.error
    readonly property color fillTone: toastWindow.warn ? toastWindow.warnTone : Theme.accent
    readonly property color fillInk: toastWindow.warn ? Theme.fgError : Theme.fgAccent

    // entry: { icon, label, detail, warn, swatch, key, ms }. icon is a name from
    // the list above, raw svg path data, or a single glyph
    function present(entry) {
        const icon = entry.icon || "";
        // a short name from the list, or any material symbol by its own name
        const named = toastWindow.icons[icon] || (/^[a-z0-9_]{3,}$/.test(icon) ? icon : undefined);
        const isPath = named !== undefined || /^[Mm][\d\s.,-]/.test(icon);
        const isGlyph = !isPath && icon.length > 0 && icon.length <= 2;
        toastWindow.currentKey = entry.key || "";
        toastWindow.hasSwatch = entry.swatch !== undefined;
        if (entry.swatch !== undefined)
            toastWindow.swatch = entry.swatch;

        toastWindow.iconPath = named || (isPath ? icon : (isGlyph ? "" : toastWindow.icons["info"]));
        toastWindow.iconGlyph = isGlyph ? icon : "";
        toastWindow.label = entry.label || "";
        toastWindow.detail = entry.detail || "";
        toastWindow.warn = entry.warn === true;
        hideTimer.interval = entry.ms > 0 ? entry.ms : (toastWindow.queue.length > 0 ? 2000 : 2600);
        toastWindow.popIn();
    }

    // a picked colour shows as itself rather than as an icon
    function popupSwatch(hex, text) {
        toastWindow.present({
            "swatch": hex,
            "label": text
        });
    }

    // feedback for something the user just did: shown at once, over anything
    function popup(icon, text, isWarn) {
        toastWindow.present({
            "icon": icon,
            "label": text,
            "warn": isWarn === true
        });
    }

    // something that happened on its own: waits behind whatever is showing
    function enqueue(entry) {
        if (toastWindow.shown && entry.key && entry.key === toastWindow.currentKey) {
            toastWindow.present(entry);
            return ;
        }
        const q = toastWindow.queue.filter((e) => {
            return !(entry.key && e.key === entry.key);
        });
        q.push(entry);
        // a burst past the cap sheds the oldest plain entry; warnings stay
        if (q.length > toastWindow.queueCap) {
            const drop = q.findIndex((e) => {
                return !e.warn;
            });
            q.splice(drop >= 0 ? drop : 0, 1);
        }
        toastWindow.queue = q;
        if (!toastWindow.shown && !nextTimer.running)
            toastWindow.showNext();

    }

    function showNext() {
        if (toastWindow.queue.length === 0)
            return ;

        const q = toastWindow.queue.slice();
        const entry = q.shift();
        toastWindow.queue = q;
        toastWindow.present(entry);
    }

    // the params have to be set before the flag flips: a Behavior reads the
    // previous value of anything its animation binds to
    function popIn() {
        const fresh = !toastWindow.shown;
        pillFade.duration = Theme.durEnter;
        pillFade.easing.bezierCurve = Theme.easeEmphasizedDecel;
        pillDrop.duration = Theme.durEnter;
        pillDrop.easing.bezierCurve = Theme.easeEmphasizedDecel;
        pillPop.duration = Theme.durEnter;
        pillPop.easing.type = Easing.OutBack;
        pillPop.easing.overshoot = Theme.emphasizedOvershoot;
        toastWindow.shown = true;
        hideTimer.restart();
        pillJelly.kickAfter(0.14, Math.round(Theme.durEnter * 0.35));
        toastWindow.flashUp(fresh);
    }

    // a new toast lands filled; one replacing it in place fills up again
    function flashUp(fresh) {
        flashSettle.stop();
        flashRise.stop();
        if (fresh)
            toastWindow.flash = 1;
        else
            flashRise.start();
        flashHold.interval = (fresh ? Theme.durEnter : Theme.durShort) + toastWindow.flashHoldMs;
        flashHold.restart();
        shakeRun.stop();
        toastWindow.shakePhase = 1;
        if (toastWindow.warn)
            shakeRun.start();

    }

    function popOut() {
        pillFade.duration = Theme.durExit;
        pillFade.easing.bezierCurve = Theme.easeEmphasizedAccel;
        pillDrop.duration = Theme.durExit;
        pillDrop.easing.bezierCurve = Theme.easeEmphasizedAccel;
        pillPop.duration = Theme.durExit;
        pillPop.easing.bezierCurve = Theme.easeEmphasizedAccel;
        pillPop.easing.type = Easing.Bezier;
        toastWindow.shown = false;
    }

    color: "transparent"
    exclusiveZone: 0
    visible: pill.opacity > 0.01 && Monitors.surfacesUp
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    implicitWidth: Math.max(Theme.dp(160), pill.width + Theme.dp(40))
    implicitHeight: Theme.dp(88)
    margins.top: Theme.dp(10)
    BackgroundEffect.blurRegion: (Theme.blurAmount > 0 && toastWindow.visible) ? toastBlur : null

    anchors {
        top: true
    }

    // a toast is not a target; clicks belong to whatever is under it
    mask: Region {}

    Timer {
        id: hideTimer

        interval: 2600
        onTriggered: {
            toastWindow.popOut();
            if (toastWindow.queue.length > 0)
                nextTimer.start();

        }
    }

    // lets the last one finish leaving before the next comes in
    Timer {
        id: nextTimer

        interval: Theme.durExit + 90
        onTriggered: toastWindow.showNext()
    }

    Timer {
        id: flashHold

        onTriggered: flashSettle.start()
    }

    NumberAnimation {
        id: flashRise

        target: toastWindow
        property: "flash"
        to: 1
        duration: Theme.durShort
        easing.type: Easing.Bezier
        easing.bezierCurve: Theme.easeEmphasizedDecel
    }

    // the fill draws back into the disc behind the icon
    NumberAnimation {
        id: flashSettle

        target: toastWindow
        property: "flash"
        to: 0
        duration: Theme.ms(560)
        easing.type: Easing.Bezier
        easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
    }

    SequentialAnimation {
        id: shakeRun

        PauseAnimation {
            duration: Math.round(Theme.durEnter * 0.55)
        }

        NumberAnimation {
            target: toastWindow
            property: "shakePhase"
            from: 0
            to: 1
            duration: Theme.ms(480)
        }

    }

    Region {
        id: toastBlur

        // scaled about its centre, then hung from its top edge by the jelly
        readonly property real paintedX: pill.x + toastWindow.shakeX + pill.width * (1 - pill.scale * pillJelly.xScale) / 2
        readonly property real paintedY: pill.y + pillJelly.yScale * pill.height * (1 - pill.scale) / 2
        readonly property real paintedWidth: pill.width * pill.scale * pillJelly.xScale
        readonly property real paintedHeight: pill.height * pill.scale * pillJelly.yScale

        // stadium pills need the 1px horizontal inset or the hard mask edge shows
        x: Math.ceil(toastBlur.paintedX) + 1
        y: Math.ceil(toastBlur.paintedY)
        width: Math.max(0, Math.floor(toastBlur.paintedX + toastBlur.paintedWidth) - Math.ceil(toastBlur.paintedX) - 2)
        height: Math.max(0, Math.floor(toastBlur.paintedY + toastBlur.paintedHeight) - Math.ceil(toastBlur.paintedY))
        radius: Math.round(pill.radius * pill.scale)
    }

    Rectangle {
        id: pill

        anchors.horizontalCenter: parent.horizontalCenter
        y: toastWindow.shown ? Theme.dp(20) : Theme.dp(2)
        height: toastWindow.pillHeight
        width: toastWindow.discInset + toastWindow.discSize + toastWindow.iconGap + labelText.width + (detailText.visible ? toastWindow.iconGap + detailText.width : 0) + toastWindow.pillPad
        radius: Theme.pill(height)
        color: Theme.bg
        opacity: toastWindow.shown ? 1 : 0
        scale: toastWindow.shown ? 1 : 0.92
        readonly property bool jellyWobbling: pillJelly.wobbling
        // it drops in from the top edge, so it hangs from there as it settles
        transform: [
            Jelly {
                id: pillJelly

                target: pill
                anchorY: 0
                frequency: 4.6
            },
            Translate {
                x: toastWindow.shakeX
            }
        ]

        TextMetrics {
            id: labelMetrics

            text: toastWindow.label
            font.family: Theme.fontFamily
            font.bold: true
            font.pixelSize: Theme.fontBodyMd
            font.variableAxes: Theme.axes(Theme.fontBodyMd, 640, 0)
        }

        TextMetrics {
            id: detailMetrics

            text: toastWindow.detail
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontBodyMd
        }

        Behavior on y {
            NumberAnimation {
                id: pillDrop

                duration: Theme.durEnter
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

        }

        Behavior on opacity {
            NumberAnimation {
                id: pillFade

                duration: Theme.durEnter
                easing.type: Easing.Bezier
                easing.bezierCurve: Theme.easeEmphasizedDecel
            }

        }

        Behavior on scale {
            NumberAnimation {
                id: pillPop

                duration: Theme.durEnter
                easing.type: Easing.OutBack
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

        // the resting words, on the dark pill
        Text {
            id: labelText

            anchors.left: parent.left
            anchors.leftMargin: toastWindow.discInset + toastWindow.discSize + toastWindow.iconGap
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Math.ceil(labelMetrics.advanceWidth), toastWindow.labelMax)
            elide: Text.ElideRight
            text: toastWindow.label
            color: Theme.text
            font.family: Theme.fontFamily
            font.bold: true
            font.pixelSize: Theme.fontBodyMd
            font.variableAxes: Theme.axes(Theme.fontBodyMd, 640, 0)
        }

        Text {
            id: detailText

            anchors.left: labelText.right
            anchors.leftMargin: toastWindow.iconGap
            anchors.verticalCenter: parent.verticalCenter
            visible: toastWindow.detail !== ""
            width: Math.min(Math.ceil(detailMetrics.advanceWidth), toastWindow.detailMax)
            elide: Text.ElideRight
            text: toastWindow.detail
            color: Theme.subtext
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontBodyMd
        }

        // the whole pill when it lands, then it draws back into the disc behind
        // the icon. the words are drawn again inside it in the fill's ink, so the
        // colour changes exactly where its edge passes
        ClippingRectangle {
            id: fill

            x: toastWindow.discInset * (1 - toastWindow.flash)
            y: (pill.height - fill.height) / 2
            width: toastWindow.discSize + (pill.width - toastWindow.discSize) * toastWindow.flash
            height: toastWindow.discSize + (pill.height - toastWindow.discSize) * toastWindow.flash
            radius: Theme.pill(fill.height)
            color: toastWindow.fillTone
            // a picked colour is its own disc at rest
            visible: !toastWindow.hasSwatch || toastWindow.flash > 0.001

            Text {
                x: labelText.x - fill.x
                y: labelText.y - fill.y
                width: labelText.width
                visible: toastWindow.flash > 0.001
                elide: Text.ElideRight
                text: toastWindow.label
                color: toastWindow.fillInk
                font: labelText.font
            }

            Text {
                x: detailText.x - fill.x
                y: detailText.y - fill.y
                width: detailText.width
                visible: detailText.visible && toastWindow.flash > 0.001
                elide: Text.ElideRight
                text: toastWindow.detail
                color: toastWindow.fillInk
                font: detailText.font
            }

        }

        Item {
            id: leadIcon

            x: toastWindow.discInset
            anchors.verticalCenter: parent.verticalCenter
            width: toastWindow.discSize
            height: toastWindow.discSize

            Rectangle {
                visible: toastWindow.hasSwatch
                anchors.fill: parent
                radius: Theme.pill(height)
                color: toastWindow.swatch
                // a pick close to the pill's own colour would vanish without this
                border.color: Theme.alpha(Theme.text, 0.3)
                border.width: 1
            }

            Icon {
                visible: !toastWindow.hasSwatch && /^[a-z0-9_]+$/.test(toastWindow.iconPath)
                anchors.centerIn: parent
                name: visible ? toastWindow.iconPath : ""
                size: toastWindow.glyphSize
                fill: 1
                color: toastWindow.fillInk
            }

            Text {
                visible: !toastWindow.hasSwatch && toastWindow.iconGlyph !== ""
                anchors.centerIn: parent
                text: toastWindow.iconGlyph
                color: toastWindow.fillInk
                font.family: Theme.fontFamily
                font.pixelSize: Theme.dp(18)
            }

            Shape {
                visible: !toastWindow.hasSwatch && toastWindow.iconGlyph === "" && !/^[a-z0-9_]+$/.test(toastWindow.iconPath)
                width: 24
                height: 24
                scale: toastWindow.glyphSize / 24
                anchors.centerIn: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: toastWindow.fillInk
                    strokeWidth: 0

                    PathSvg {
                        path: /^[a-z0-9_]+$/.test(toastWindow.iconPath) ? "" : toastWindow.iconPath
                    }

                }

            }

        }

    }

    IpcHandler {
        target: "toast"

        function show(icon: string, label: string): void {
            toastWindow.popup(icon, label, false);
        }

        function warn(icon: string, label: string): void {
            toastWindow.popup(icon, label, true);
        }
    }
}
