import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.lucidui
import "Search.js" as Search

FloatingWindow {
    id: monitorRoot
    title: I18n.tr("System Monitor")
    visible: true
    implicitWidth: Theme.dp(1280)
    implicitHeight: Theme.dp(860)
    minimumSize.width: Theme.dp(1050)
    minimumSize.height: Theme.dp(700)
    color: Theme.bgOpaque
    onClosed: Qt.quit()

    property string page: "overview"
    readonly property var pages: [
        {
            key: "overview",
            label: I18n.tr("Overview"),
            icon: "dashboard"
        },
        {
            key: "processes",
            label: I18n.tr("Processes"),
            icon: "list"
        },
        {
            key: "cpu",
            label: I18n.tr("Processor"),
            icon: "memory"
        },
        {
            key: "memory",
            label: I18n.tr("Memory"),
            icon: "memory_alt"
        },
        {
            key: "disks",
            label: I18n.tr("Disks"),
            icon: "hard_drive"
        },
        {
            key: "network",
            label: I18n.tr("Network"),
            icon: "lan"
        },
        {
            key: "gpu",
            label: I18n.tr("Graphics"),
            icon: "developer_board"
        }
    ]
    readonly property string pageTitle: (pages.find(p => p.key === page) || pages[0]).label
    property var snapshot: ({})
    property var histories: emptyHistory()
    property bool paused: false
    property int intervalSeconds: 2
    property string sortKey: "cpu"
    property bool descending: true
    property bool mineOnly: false
    property string query: ""
    property var selected: null
    property var details: ({})
    property bool detailsOpen: true
    property var searchInput: null
    property var pending: null
    property bool forceEnd: false
    property string message: ""
    property string backendError: ""
    property double lastSampleAt: 0
    property double clockNow: Date.now()
    readonly property bool ready: lastSampleAt > 0
    readonly property bool stale: !paused && ready && clockNow - lastSampleAt > Math.max(8000, intervalSeconds * 3000)
    readonly property bool canEnd: selected !== null && selected.uid === snapshot.uid && selected.pid > 1 && !signalProcess.running
    readonly property string selectionKey: selected ? selected.pid + ":" + selected.start : ""
    readonly property string helper: Qt.resolvedUrl("collector.py").toString().replace(/^file:\/\//, "")
    readonly property real diskRead: (snapshot.disks || []).filter(d => !/^(dm-|md)/.test(d.name)).reduce((sum, d) => sum + d.read, 0)
    readonly property real diskWrite: (snapshot.disks || []).filter(d => !/^(dm-|md)/.test(d.name)).reduce((sum, d) => sum + d.write, 0)
    readonly property alias processModel: processes
    readonly property alias surface: surface
    readonly property var rows: {
        const needle = Search.key(query.trim());
        let list = (snapshot.processes || []).filter(p => (!mineOnly || p.uid === snapshot.uid) && (!needle || Search.key(p.name + " " + p.command + " " + p.pid + " " + p.user).indexOf(needle) >= 0));
        const key = sortKey, direction = descending ? -1 : 1;
        list.sort((a, b) => {
            const cmp = typeof a[key] === "string" ? a[key].localeCompare(b[key]) : a[key] - b[key];
            return cmp ? cmp * direction : a.pid - b.pid;
        });
        return list;
    }
    onRowsChanged: {
        for (let i = 0; i < rows.length; ++i) {
            if (i < processes.count)
                processes.set(i, rows[i]);
            else
                processes.append(rows[i]);
        }
        if (processes.count > rows.length)
            processes.remove(rows.length, processes.count - rows.length);
    }
    onPausedChanged: {
        sampler.running = !paused;
        if (!paused)
            backendError = "";
    }
    onSelectionKeyChanged: {
        details = {};
        detailProcess.running = false;
        if (selected) {
            detailProcess.command = ["python3", helper, "--details", String(selected.pid), selected.start];
            detailProcess.running = true;
        }
    }
    Component.onCompleted: sampler.running = true

    function emptyHistory() {
        return {
            cpu: [],
            memory: [],
            disk: [],
            down: [],
            up: [],
            swap: [],
            diskRead: [],
            diskWrite: []
        };
    }
    function history(key) {
        return histories[key] || [];
    }
    function number(value, digits) {
        return value === undefined || value === null || !isFinite(value) ? "—" : Number(value).toLocaleString(I18n.locale, "f", digits);
    }
    function bytes(value) {
        if (value === undefined || value === null || value < 0)
            return "—";
        const units = ["B", "KiB", "MiB", "GiB", "TiB"];
        let n = value, i = 0;
        while (n >= 1024 && i < units.length - 1) {
            n /= 1024;
            ++i;
        }
        return number(n, i > 1 ? 1 : 0) + " " + units[i];
    }
    function rate(value) {
        return value === undefined || value === null || value < 0 ? "—" : bytes(value) + I18n.tr("/s");
    }
    function percent(value, total) {
        return total > 0 ? value * 100 / total : 0;
    }
    function duration(value) {
        if (value === undefined || value === null)
            return "—";
        const sec = Math.floor(value), days = Math.floor(sec / 86400), hours = Math.floor(sec % 86400 / 3600), mins = Math.floor(sec % 3600 / 60);
        if (days)
            return I18n.tr("%1 d %2 h", number(days, 0), number(hours, 0));
        if (hours)
            return I18n.tr("%1 h %2 min", number(hours, 0), number(mins, 0));
        return I18n.tr("%1 min %2 s", number(mins, 0), number(sec % 60, 0));
    }
    function stateName(state) {
        switch (state) {
        case "R":
            return I18n.tr("Running");
        case "S":
            return I18n.tr("Sleeping");
        case "D":
            return I18n.tr("Disk wait");
        case "T":
            return I18n.tr("Stopped");
        case "t":
            return I18n.tr("Tracing");
        case "Z":
            return I18n.tr("Zombie");
        case "I":
            return I18n.tr("Idle");
        default:
            return state || "—";
        }
    }
    function identity(a, b) {
        return a && b && a.pid === b.pid && a.start === b.start;
    }
    function select(process) {
        if (process)
            selected = Object.assign({}, process);
    }
    function sort(key) {
        if (sortKey === key)
            descending = !descending;
        else {
            sortKey = key;
            descending = ["cpu", "memory", "readRate", "writeRate"].indexOf(key) >= 0;
        }
    }
    function receive(data) {
        try {
            const next = JSON.parse(data);
            if (!Array.isArray(next.processes))
                throw new Error("Invalid snapshot");
            snapshot = next;
            lastSampleAt = Date.now();
            backendError = "";
            let values = {
                cpu: next.cpu,
                memory: percent(next.memoryUsed, next.memoryTotal),
                disk: percent(next.diskUsed, next.diskUsed + next.diskFree),
                swap: percent(next.swapUsed, next.swapTotal),
                down: next.down,
                up: next.up,
                diskRead: diskRead,
                diskWrite: diskWrite
            };
            for (let i = 0; i < (next.coreIds || []).length; ++i)
                values[next.coreIds[i]] = next.cores[i];
            for (const net of next.interfaces || []) {
                values["net:" + net.name + ":down"] = net.down;
                values["net:" + net.name + ":up"] = net.up;
            }
            for (const disk of next.disks || []) {
                values["disk:" + disk.name + ":read"] = disk.read;
                values["disk:" + disk.name + ":write"] = disk.write;
            }
            for (const gpu of next.gpus || [])
                if (gpu.usage !== null)
                    values["gpu:" + gpu.name] = gpu.usage;
            let updated = {};
            for (const key of Object.keys(values))
                updated[key] = history(key).concat([values[key]]).slice(-60);
            histories = updated;
            if (selected)
                selected = next.processes.find(p => identity(p, selected)) || null;
        } catch (e) {
            backendError = I18n.tr("Could not read the system sample.");
        }
    }
    function restart() {
        sampler.running = false;
        paused = false;
        backendError = "";
        sampler.running = true;
    }
    function changeInterval() {
        sampler.running = false;
        intervalSeconds = intervalSeconds === 1 ? 2 : intervalSeconds === 2 ? 5 : 1;
        histories = emptyHistory();
        if (!paused)
            sampler.running = true;
    }
    function askEnd(force) {
        if (canEnd) {
            pending = Object.assign({}, selected);
            forceEnd = force;
        }
    }
    function present() {
        for (const top of ToplevelManager.toplevels.values)
            if (top.appId === "lucid.monitor") {
                top.activate();
                break;
            }
    }
    function friendlyError(reply) {
        if (reply.code === 1 || reply.code === 13)
            return I18n.tr("Permission denied.");
        if (reply.code === 2 || reply.code === 3)
            return I18n.tr("The process has already exited.");
        if (reply.error === "This system process cannot be terminated.") // i18n-skip
            return I18n.tr("This system process cannot be terminated.");
        if (reply.error === "Process changed. Refresh and select it again.") // i18n-skip
            return I18n.tr("Process changed. Refresh and select it again.");
        if (reply.error === "You can only terminate your own processes.") // i18n-skip
            return I18n.tr("You can only terminate your own processes.");
        return I18n.tr(reply.error || "The operation could not be completed."); // i18n-dynamic
    }

    ListModel {
        id: processes
    }
    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: monitorRoot.clockNow = Date.now()
    }
    Timer {
        id: messageTimer
        interval: 7000
        onTriggered: monitorRoot.message = ""
    }
    Process {
        id: sampler
        command: ["python3", "-u", monitorRoot.helper, "--interval", String(monitorRoot.intervalSeconds)]
        stdout: SplitParser {
            onRead: data => monitorRoot.receive(data)
        }
        stderr: SplitParser {
            onRead: data => {
                if (data)
                    console.warn("monitor collector: " + data);
            }
        }
        onExited: (code, status) => {
            if (!monitorRoot.paused && code !== 0)
                monitorRoot.backendError = I18n.tr("The collector stopped. Refresh to try again.");
        }
    }
    Process {
        id: detailProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    if (!reply.ok || monitorRoot.identity(reply, monitorRoot.selected))
                        monitorRoot.details = reply;
                } catch (e) {
                    monitorRoot.details = {
                        error: true
                    };
                }
            }
        }
    }
    Process {
        id: signalProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const reply = JSON.parse(text);
                    monitorRoot.message = reply.ok ? I18n.tr("Termination request sent.") : monitorRoot.friendlyError(reply);
                } catch (e) {
                    monitorRoot.message = I18n.tr("The operation could not be completed.");
                }
                messageTimer.restart();
            }
        }
    }
    IpcHandler {
        target: "monitor"
        function open(): void {
            monitorRoot.present();
        }
        function status(): string {
            return JSON.stringify({
                count: (monitorRoot.snapshot.processes || []).length,
                paused: monitorRoot.paused,
                cpu: monitorRoot.snapshot.cpu,
                memoryTotal: monitorRoot.snapshot.memoryTotal,
                error: monitorRoot.backendError,
                language: I18n.language,
                page: monitorRoot.page,
                devices: (monitorRoot.snapshot.disks || []).length,
                interfaces: (monitorRoot.snapshot.interfaces || []).length,
                gpus: (monitorRoot.snapshot.gpus || []).length
            });
        }
        function navigate(key: string): void {
            if (monitorRoot.pages.some(p => p.key === key))
                monitorRoot.page = key;
        }
        function pause(value: bool): void {
            monitorRoot.paused = value;
        }
        function search(text: string): void {
            monitorRoot.query = text;
            monitorRoot.page = "processes";
        }
        function inspect(pid: int): void {
            monitorRoot.select((monitorRoot.snapshot.processes || []).find(p => p.pid === pid));
            monitorRoot.page = "processes";
        }
        function quit(): void {
            Qt.quit();
        }
    }

    Item {
        id: surface
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
            if (ctrl && event.key === Qt.Key_F) {
                monitorRoot.page = "processes";
                Qt.callLater(() => {
                    if (monitorRoot.searchInput)
                        monitorRoot.searchInput.forceActiveFocus();
                });
                event.accepted = true;
            } else if (ctrl && (event.key === Qt.Key_Q || event.key === Qt.Key_W)) {
                Qt.quit();
                event.accepted = true;
            } else if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_7) {
                monitorRoot.page = monitorRoot.pages[event.key - Qt.Key_1].key;
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape) {
                monitorRoot.pending = null;
                event.accepted = true;
            }
        }
        RowLayout {
            anchors.fill: parent
            spacing: 0
            Rectangle {
                Layout.preferredWidth: Theme.dp(104)
                Layout.fillHeight: true
                color: Theme.bgOpaque
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.dp(8)
                    spacing: Theme.dp(4)
                    Item {
                        Layout.preferredHeight: Theme.dp(20)
                    }
                    Repeater {
                        model: monitorRoot.pages
                        delegate: NavigationItem {
                            required property var modelData
                            Layout.fillWidth: true
                            text: modelData.label
                            icon: modelData.icon
                            selected: monitorRoot.page === modelData.key
                            onClicked: monitorRoot.page = modelData.key
                        }
                    }
                    Item {
                        Layout.fillHeight: true
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: Theme.dp(12)
                Layout.rightMargin: Theme.dp(12)
                Layout.bottomMargin: Theme.dp(12)
                color: Theme.surfaceLowest
                radius: Theme.shapeXl
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.dp(28)
                    spacing: Theme.dp(24)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.dp(10)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Theme.dp(3)
                            LText {
                                text: I18n.tr("System Monitor")
                                role: "headlineMedium"
                            }
                            RowLayout {
                                spacing: Theme.dp(6)
                                Rectangle {
                                    implicitWidth: Theme.dp(6)
                                    implicitHeight: Theme.dp(6)
                                    radius: width / 2
                                    color: monitorRoot.paused || monitorRoot.stale ? Theme.subtext : Theme.primary
                                }
                                LText {
                                    text: monitorRoot.pageTitle + " · " + (monitorRoot.paused ? I18n.tr("Paused") : monitorRoot.ready ? I18n.tr("Live · every %1 s", monitorRoot.number(monitorRoot.intervalSeconds, 0)) : I18n.tr("Reading system…"))
                                    role: "bodySmall"
                                    color: Theme.subtext
                                }
                            }
                        }
                        Button {
                            text: I18n.tr("%1 s", monitorRoot.number(monitorRoot.intervalSeconds, 0))
                            variant: "outlined"
                            onClicked: monitorRoot.changeInterval()
                        }
                        Button {
                            text: monitorRoot.paused ? I18n.tr("Resume") : I18n.tr("Pause")
                            icon: monitorRoot.paused ? "play_arrow" : "pause"
                            variant: "tonal"
                            onClicked: monitorRoot.paused = !monitorRoot.paused
                        }
                        IconButton {
                            icon: "refresh"
                            onClicked: monitorRoot.restart()
                        }
                    }
                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        sourceComponent: monitorRoot.page === "overview" ? overview : monitorRoot.page === "processes" ? processPage : resources
                    }
                    Component {
                        id: overview
                        OverviewPage {
                            app: monitorRoot
                        }
                    }
                    Component {
                        id: processPage
                        ProcessesPage {
                            app: monitorRoot
                        }
                    }
                    Component {
                        id: resources
                        ResourcesPage {
                            app: monitorRoot
                        }
                    }
                    LText {
                        Layout.fillWidth: true
                        role: "bodySmall"
                        elide: Text.ElideRight
                        color: monitorRoot.backendError || monitorRoot.stale ? Theme.error : Theme.subtext
                        text: monitorRoot.backendError || (monitorRoot.stale ? I18n.tr("Data stream interrupted. Refresh to try again.") : monitorRoot.message) || I18n.tr("%1 processes · History: %2 s · Ctrl+F to search", (monitorRoot.snapshot.processes || []).length, monitorRoot.number(monitorRoot.intervalSeconds * 60, 0))
                    }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: monitorRoot.pending !== null
            color: Theme.alpha("#000000", 0.55)
            MouseArea {
                anchors.fill: parent
                onClicked: monitorRoot.pending = null
            }
            Rectangle {
                anchors.centerIn: parent
                width: Theme.dp(470)
                height: confirmation.implicitHeight + Theme.dp(48)
                radius: Theme.rad(28)
                color: Theme.surfaceHigh
                MouseArea {
                    anchors.fill: parent
                }
                ColumnLayout {
                    id: confirmation
                    anchors.fill: parent
                    anchors.margins: Theme.dp(24)
                    spacing: Theme.dp(18)
                    Icon {
                        name: "warning"
                        color: Theme.error
                        size: Theme.dp(28)
                    }
                    LText {
                        text: monitorRoot.forceEnd ? I18n.tr("Force quit this process?") : I18n.tr("End this process?")
                        role: "titleLarge"
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                    LText {
                        text: (monitorRoot.pending ? monitorRoot.pending.name + " (PID " + monitorRoot.pending.pid + ")\n\n" : "") + (monitorRoot.forceEnd ? I18n.tr("The process will be killed immediately. Unsaved work may be lost.") : I18n.tr("The process will be asked to exit. Unsaved work may be lost.")) // i18n-skip
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        color: Theme.subtext
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        Button {
                            text: I18n.tr("Cancel")
                            variant: "text"
                            onClicked: monitorRoot.pending = null
                        }
                        Button {
                            text: monitorRoot.forceEnd ? I18n.tr("Force quit") : I18n.tr("End process")
                            danger: true
                            onClicked: {
                                if (!monitorRoot.pending)
                                    return;
                                signalProcess.command = ["python3", monitorRoot.helper, "--signal", String(monitorRoot.pending.pid), monitorRoot.pending.start, monitorRoot.forceEnd ? "kill" : "term"];
                                signalProcess.running = true;
                                monitorRoot.pending = null;
                            }
                        }
                    }
                }
            }
        }
    }
}
