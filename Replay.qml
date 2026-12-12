pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string state: "idle"
    property string lastError: ""
    property string output: ""
    readonly property bool active: recorder.running
    readonly property bool ready: root.state === "recording"

    function start(display) {
        if (recorder.running)
            return;
        if (Capture.active) {
            root.lastError = I18n.tr("Stop the screen recording before starting replay.");
            return;
        }
        root.output = display;
        root.lastError = "";
        root.state = "starting";
        recorder.command = ["python3", "-u", Qt.resolvedUrl("lucidshot/replay.py").toString().replace("file://", ""), "--output", display, "--folder", Capture.folder + "/Replays", "--seconds", String(Math.max(30, Math.min(120, Prefs.replaySeconds))), "--fps", String(Prefs.replayFps === 60 ? 60 : 30)].concat(Prefs.replayAudio ? ["--audio"] : []);
        recorder.running = true;
    }

    function stop() {
        if (!recorder.running)
            return;
        root.state = "stopping";
        recorder.write("stop\n");
    }

    function save() {
        if (root.ready)
            recorder.write("save\n");
        else
            root.lastError = I18n.tr("Start replay recording first.");
    }

    Process {
        id: recorder
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const event = JSON.parse(line);
                    root.state = event.state;
                    if (event.error)
                        root.lastError = event.error;
                } catch (e) {
                    root.lastError = String(e);
                }
            }
        }
        stderr: StdioCollector {
            id: diagnostics
        }
        onExited: code => {
            root.state = "idle";
            if (code !== 0 && root.lastError === "")
                root.lastError = diagnostics.text.trim().slice(-400);
        }
    }

    IpcHandler {
        target: "replay"
        function start(output: string): void {
            root.start(output);
        }
        function stop(): void {
            root.stop();
        }
        function save(): void {
            root.save();
        }
        function status(): string {
            return JSON.stringify({
                state: root.state,
                output: root.output,
                error: root.lastError
            });
        }
    }
}
