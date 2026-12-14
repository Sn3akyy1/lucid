import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.lucidicons

// the printers app's process side: printd.py reads cups and changes it, this
// keeps its last word (printers, jobs) for the window and passes requests on.
// one window; it lingers five minutes after it closes
Scope {
    id: app

    property bool ready: false
    // started at login to watch for trouble: no window, and it stays
    readonly property bool background: Quickshell.env("PRINT_BACKGROUND") === "1"
    // notices are on (the autostart entry is there): this process stays too
    property bool watching: false
    property bool windowOpen: false
    property string startPage: Quickshell.env("PRINT_PAGE") || ""
    // the helper's last snapshot
    property var printers: []
    property var jobs: []
    // this user's finished jobs, newest first
    property var done: []
    // cups shares the printers marked shared / keeps a day of copies to reprint
    property bool sharing: false
    property bool keepJobs: false
    // "" when cups answers; "nocups" (not running) | "missing" (not installed) otherwise
    property string trouble: ""
    property bool heard: false
    // lucid's legacy icons are on: the window shows print.svg, as launchers do
    property bool legacyIcons: false
    property int _nextId: 1
    property var _pending: ({})
    property var _queue: []
    readonly property var printApp: app
    readonly property var window: loader.item

    signal failed(string op, var reply)
    // how far the scan running now has got, 0..1
    signal scanProgress(real t)

    function call(op, args, cb) {
        const req = Object.assign({}, args || {});
        req.op = op;
        req.id = app._nextId++;
        if (cb)
            app._pending[req.id] = cb;

        const line = JSON.stringify(req) + "\n";
        if (daemon.running && app.ready)
            daemon.write(line);
        else
            app._queue.push(line);
    }

    function receive(line) {
        let m;
        try {
            m = JSON.parse(line);
        } catch (e) {
            return ;
        }
        if (m.ev === "ready") {
            app.ready = true;
            app.call("words", {
                "words": {
                    "app": I18n.tr("Printers"),
                    "stuckTitle": I18n.tr("%1 has stopped"),
                    "stuckBody": I18n.tr("It has not moved for a minute. Is its orange lamp flashing?"),
                    "look": I18n.tr("See why")
                }
            });
            const q = app._queue;
            app._queue = [];
            for (const l of q) daemon.write(l)
            return ;
        }
        if (m.ev === "scan") {
            app.scanProgress(m.t);
            return ;
        }
        if (m.ev === "state") {
            app.printers = m.printers || [];
            app.jobs = m.jobs || [];
            app.trouble = m.ok ? "" : (m.error || "nocups");
            app.watching = m.background === true;
            app.done = m.done || [];
            app.sharing = m.sharing === true;
            app.keepJobs = m.keepJobs === true;
            app.heard = true;
            return ;
        }
        if (m.id !== undefined) {
            const cb = app._pending[m.id];
            delete app._pending[m.id];
            if (cb)
                cb(m);
            else if (m.ok === false)
                console.warn("print: " + (m.detail || m.error));
        }
    }

    function printer(name) {
        return app.printers.find((p) => {
            return p.name === name;
        }) || null;
    }

    function jobsOf(name) {
        return app.jobs.filter((j) => {
            return j.printer === name;
        });
    }

    // lucid's own test page, in the window's language and the theme's colours
    function testPage(p, cb) {
        const papers = {
            "na_letter_8.5x11in": I18n.tr("Letter"),
            "na_oficio_8.5x13.4in": I18n.tr("Oficio"),
            "na_legal_8.5x14in": I18n.tr("Legal"),
            "iso_a4_210x297mm": "A4" // i18n-skip
        };
        app.call("test", {
            "printer": p.name,
            "title": I18n.tr("Lucid test page"),
            "paper": papers[p.media] || p.media,
            "when": new Date().toLocaleString(I18n.locale, I18n.locale.dateTimeFormat(Locale.ShortFormat)),
            "theme": [[Theme.primary.toString(), I18n.tr("Primary")], [Theme.secondary.toString(), I18n.tr("Secondary")], [Theme.tertiary.toString(), I18n.tr("Tertiary")], [Theme.primaryContainer.toString(), I18n.tr("Container")], [Theme.error.toString(), I18n.tr("Error")]],
            "words": {
                "title": I18n.tr("Your printer works"),
                "lead": I18n.tr("If you can read this, it is printing well. Check the colours and the fine lines below."),
                "colour": I18n.tr("Colour"),
                "theme": I18n.tr("Your theme"),
                "greys": I18n.tr("Greys"),
                "detail": I18n.tr("Fine detail"),
                "lines": I18n.tr("Lines"),
                "sizes": I18n.tr("Text sizes"),
                "edges": I18n.tr("If all four corner marks show, the paper went in straight."),
                "printer": I18n.tr("Printer"),
                "driver": I18n.tr("Driver"),
                "connection": I18n.tr("Connection"),
                "paper": I18n.tr("Paper"),
                "made": I18n.tr("Made with Lucid"),
                "cyan": I18n.tr("Cyan"),
                "magenta": I18n.tr("Magenta"),
                "yellow": I18n.tr("Yellow"),
                "black": I18n.tr("Black"),
                "red": I18n.tr("Red"),
                "green": I18n.tr("Green"),
                "blue": I18n.tr("Blue")
            }
        }, cb);
    }

    function open(page) {
        idle.stop();
        if (!app.windowOpen) {
            app.startPage = page || "";
            app.windowOpen = true;
        } else if (loader.item) {
            loader.item.present(page || "");
        }
    }

    function closeWindow() {
        app.windowOpen = false;
        idle.restart();
    }

    Component.onCompleted: {
        if (!app.background)
            app.open(app.startPage);

    }

    Process {
        id: daemon

        command: ["python3", Qt.resolvedUrl("printd.py").toString().replace("file://", "")]
        running: true
        stdinEnabled: true
        onExited: (code) => {
            app.ready = false;
            console.warn("print: the helper stopped (" + code + "), starting it again");
            restart.start();
        }

        stdout: SplitParser {
            onRead: (data) => {
                return app.receive(data);
            }
        }

        stderr: SplitParser {
            onRead: (data) => {
                return console.warn("printd: " + data);
            }
        }

    }

    Timer {
        id: restart

        interval: 800
        onTriggered: daemon.running = true
    }

    Timer {
        id: idle

        interval: Quickshell.env("PRINT_EXIT_ON_CLOSE") === "1" ? 0 : 300000
        onTriggered: {
            if (!app.windowOpen && !app.background && !app.watching)
                Qt.quit();

        }
    }

    Loader {
        id: loader

        active: app.windowOpen

        sourceComponent: PrintWindow {
            app: printApp
            startPage: printApp.startPage
        }

    }

    // lucid's prefs, read only: which of lucid's icon sets the window's icon is
    // drawn from, or none with legacy icons on
    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/lucidprefs/prefs.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const p = JSON.parse(text());
                LucidIcons.set = p.envIconSet || "gravity";
                app.legacyIcons = p.envLegacyIcons === true;
            } catch (e) {
            }
        }
    }

    IpcHandler {
        // qs ipc -p ~/.config/quickshell/print.qml call print open add
        function open(page: string): void {
            app.open(page);
        }

        function count(): int {
            return app.windowOpen ? 1 : 0;
        }

        function close(): void {
            app.closeWindow();
        }

        target: "print"
    }

}
