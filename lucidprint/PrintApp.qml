import QtQuick
import Quickshell
import Quickshell.Io
import qs

// the printers app's process side: printd.py reads cups and changes it, this
// keeps its last word (printers, jobs) for the window and passes requests on.
// one window; it lingers five minutes after it closes
Scope {
    id: app

    property bool ready: false
    property bool windowOpen: false
    property string startPage: Quickshell.env("PRINT_PAGE") || ""
    // the helper's last snapshot
    property var printers: []
    property var jobs: []
    // "" when cups answers; "nocups" | "nopycups" otherwise
    property string trouble: ""
    property bool heard: false
    property int _nextId: 1
    property var _pending: ({})
    property var _queue: []
    readonly property var printApp: app
    readonly property var window: loader.item

    signal failed(string op, var reply)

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
            const q = app._queue;
            app._queue = [];
            for (const l of q) daemon.write(l)
            return ;
        }
        if (m.ev === "state") {
            app.printers = m.printers || [];
            app.jobs = m.jobs || [];
            app.trouble = m.ok ? "" : (m.error || "nocups");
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

    Component.onCompleted: app.open(app.startPage)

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
            if (!app.windowOpen)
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
