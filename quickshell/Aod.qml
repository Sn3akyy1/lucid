pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// the always-on display: when the idle page's screen-off step comes, the screen
// dozes on the time and what came in instead of going dark. hypridle still keeps
// the time (Idle.conf asks over ipc); this decides when it wakes, and keeps the
// minute and the backlight for it. lucidaod/ only draws what it reads here
Singleton {
    id: root

    readonly property bool enabled: Prefs.loaded && Prefs.aodEnabled
    // what put it to sleep: "idle" (the screen-off step) | "manual", or "" while awake
    property string reason: ""
    readonly property bool dozing: root.reason !== ""
    property real dozedAt: 0
    // a quiet second has gone by since it dozed, so the next input is someone back
    property bool settled: false
    // what ended the last doze and after how long, for `status`: click | wheel |
    // key | input | lock | alarm | polkit | off | ipc
    property string wokeBy: ""
    property real wokeAfter: 0

    function doze(why) {
        if (root.dozing || !root.enabled)
            return ;

        root.settled = false;
        root.dozedAt = Date.now();
        root.reason = why;
        root.turn();
        WeatherSource.ensure();
        root.dimBacklight();
    }

    function wake(by) {
        if (!root.dozing)
            return ;

        root.wokeBy = by || "";
        root.wokeAfter = Date.now() - root.dozedAt;
        root.reason = "";
        root.restoreBacklight();
    }

    // a doze asked for by hand (a key, a script) lets that hand settle first:
    // nothing wakes it until the face has landed and a second more has gone by
    readonly property int handGrace: Theme.ms(1100) + 1000

    function inGrace() {
        if (root.reason !== "manual")
            return false;

        var since = Date.now() - root.dozedAt;
        return since >= 0 && since < root.handGrace;
    }

    // the face's own input
    function poke(by) {
        if (!root.dozing || root.inGrace())
            return ;

        root.wake(by);
    }

    onEnabledChanged: {
        if (!root.enabled)
            root.wake("off");

    }

    // anything at all once it has been quiet a second: a key, the pointer, a
    // bind hyprland ran without telling any surface
    IdleMonitor {
        id: wakeWatch

        enabled: root.dozing
        timeout: 1
        respectInhibitors: false
        onIsIdleChanged: {
            if (wakeWatch.isIdle)
                root.settled = true;
            else if (root.settled && !root.inGrace())
                root.wake("input");
        }
    }

    // the lock being used, or opening by itself (a fingerprint), brings the screen back
    Connections {
        function onFocusedChanged() {
            if (Lockscreen.focused)
                root.wake("lock");

        }

        function onLeavingChanged() {
            if (Lockscreen.leaving)
                root.wake("lock");

        }

        function onPhaseChanged() {
            if (Lockscreen.phase !== "idle")
                root.wake("lock");

        }

        target: Lockscreen
    }

    // something that wants to be answered: an alarm ringing, a password asked for
    Connections {
        function onRingingChanged() {
            if (Alarms.ringing.length > 0)
                root.wake("alarm");

        }

        target: Alarms
    }

    Connections {
        function onOpenChanged() {
            if (Polkit.open)
                root.wake("polkit");

        }

        target: Polkit
    }

    // ── the minute ─────────────────────────────────────────────────────────
    // the face only reads whole minutes, so it redraws once a minute and no more
    property int tick: 0
    property real lastMinute: -1

    function turn() {
        var m = Math.floor(Date.now() / 60000);
        if (m !== root.lastMinute) {
            root.lastMinute = m;
            root.tick += 1;
        }
    }

    Timer {
        running: root.dozing
        interval: 1000
        repeat: true
        onTriggered: root.turn()
    }

    // what the lock's shared parts read off the object they are handed
    readonly property var now: {
        void root.tick;
        return Loc.now();
    }
    readonly property string timeText: {
        var d = root.now;
        var h = d.getHours();
        var hh = Prefs.clock24h ? h : (h % 12 === 0 ? 12 : h % 12);
        return (Prefs.clock24h && hh < 10 ? "0" : "") + hh + ":" + (d.getMinutes() < 10 ? "0" : "") + d.getMinutes();
    }
    readonly property string hourText: root.timeText.split(":")[0]
    readonly property string minuteText: root.timeText.split(":")[1]
    readonly property string meridiem: Prefs.clock24h ? "" : (root.now.getHours() < 12 ? I18n.tr("AM") : I18n.tr("PM"))
    readonly property var locale: I18n.locale
    readonly property string lockedWord: I18n.tr("Locked")

    function tr(text, ...args) {
        return I18n.tr(text, ...args); // i18n-dynamic
    }

    // ── the backlight ──────────────────────────────────────────────────────
    // it sinks in steps with the picture, and only ever down. the level it found
    // and the last it set go to a file, so a shell restarted mid-doze still puts
    // it back. the panel is never left dimmer than it was found (a brightness key
    // pressed in the dark moves the dozing level, not the real one), and a level
    // already brought back up, by hypridle or by hand, is left where it is
    // low enough to rest the panel, bright enough to read across a room
    readonly property int dimTo: 30
    readonly property string statePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/lucid-aod-backlight"
    readonly property string dimScript: "d=$1; pct=$2; st=$3; m=$(brightnessctl -d \"$d\" m) || exit 0; c=$(brightnessctl -d \"$d\" g) || exit 0; " + "w=$((m * pct / 100)); [ \"$w\" -ge 1 ] || w=1; [ \"$c\" -gt \"$w\" ] || exit 0; last=$c; i=1; " + "while [ $i -le 8 ]; do v=$((c - (c - w) * i / 8)); [ \"$(brightnessctl -d \"$d\" g)\" = \"$last\" ] || break; " + "brightnessctl -q -d \"$d\" s \"$v\" || break; last=$v; printf '%s %s %s\\n' \"$d\" \"$c\" \"$last\" > \"$st\"; i=$((i + 1)); sleep 0.05; done"
    readonly property string restoreScript: "st=$1; [ -f \"$st\" ] || exit 0; read -r d c last < \"$st\"; rm -f \"$st\"; [ -n \"$c\" ] || exit 0; " + "cur=$(brightnessctl -d \"$d\" g) || exit 0; [ \"$cur\" -lt \"$c\" ] || exit 0; from=$cur; i=1; " + "while [ $i -le 5 ]; do v=$((from + (c - from) * i / 5)); [ \"$(brightnessctl -d \"$d\" g)\" = \"$cur\" ] || exit 0; " + "brightnessctl -q -d \"$d\" s \"$v\" || exit 0; cur=$v; i=$((i + 1)); sleep 0.03; done"
    property bool restoreWanted: false
    // the backlight is being moved for the doze, not by anyone at the keys: the
    // osd keeps its card down (lucidosd/Osd.qml). the tail outlasts the last write
    readonly property bool steering: dimProc.running || restoreProc.running || restoreLater.running || steerTail.running

    function dimBacklight() {
        root.restoreWanted = false;
        if (Idle.backlight === "")
            return ;

        dimProc.command = ["sh", "-c", root.dimScript, "sh", Idle.backlight, String(root.dimTo), root.statePath];
        dimProc.running = true;
    }

    function restoreBacklight() {
        // the idle page's dim puts its own level back on the same input: it goes first
        restoreLater.interval = (Idle.active && Prefs.idleDim && Idle.hasBacklight) ? 320 : 60;
        restoreLater.restart();
    }

    function runRestore() {
        if (root.dozing)
            return ;

        if (dimProc.running) {
            root.restoreWanted = true;
            return ;
        }
        restoreProc.running = false;
        restoreProc.command = ["sh", "-c", root.restoreScript, "sh", root.statePath];
        restoreProc.running = true;
    }

    Timer {
        id: restoreLater

        onTriggered: root.runRestore()
    }

    Timer {
        id: steerTail

        interval: 600
    }

    Process {
        id: dimProc

        onExited: {
            steerTail.restart();
            if (root.restoreWanted) {
                root.restoreWanted = false;
                root.runRestore();
            }
        }
    }

    Process {
        id: restoreProc

        onExited: steerTail.restart()
    }

    Component.onCompleted: root.runRestore()

    IpcHandler {
        target: "aod"

        // the idle page's screen-off step (Idle.conf): true if it dozed, and
        // anything else means the screen goes dark as it always did
        function idle(): bool {
            root.doze("idle");
            return root.dozing;
        }

        // by hand, to see it. not "show": the cli takes that word for itself
        function doze(): void {
            root.doze("manual");
        }

        function wake(): void {
            root.wake("ipc");
        }

        function toggle(): void {
            if (root.dozing)
                root.wake("ipc");
            else
                root.doze("manual");
        }

        function on(): void {
            Prefs.aodEnabled = true;
        }

        function off(): void {
            Prefs.aodEnabled = false;
        }

        function isDozing(): bool {
            return root.dozing;
        }

        function status(): string {
            return JSON.stringify({
                "enabled": root.enabled,
                "dozing": root.dozing,
                "reason": root.reason,
                "settled": root.settled,
                "wokeBy": root.wokeBy,
                "wokeAfterMs": Math.round(root.wokeAfter)
            });
        }

    }

}
