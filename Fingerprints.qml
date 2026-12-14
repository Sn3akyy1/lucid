import QtQuick
import Quickshell
import Quickshell.Io
pragma Singleton

// your own enrolled fingerprints, through fprintd's command-line tools. adding
// or removing one is an fprintd polkit action (auth_self_keep), so the session's
// polkit agent asks for the password; reading them asks for nothing
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER") || ""
    // fprintd's finger names, in the order a hand is read
    readonly property var fingers: ["right-thumb", "right-index-finger", "right-middle-finger", "right-ring-finger", "right-little-finger", "left-thumb", "left-index-finger", "left-middle-finger", "left-ring-finger", "left-little-finger"]

    property bool available: false
    property var enrolled: []
    // the finger being enrolled, "" when none is
    property string enrolling: ""
    property int stagesDone: 0
    // 0 when the reader did not say how many touches it wants
    property int stagesTotal: 0
    // what the reader asked for after the last touch, "" when it went fine
    property string hint: ""
    property bool removing: false
    property string lastError: ""
    // the finger being tested, "" when none is; then how the last test went:
    // "match", "no-match" or "error"
    property string testing: ""
    property string testResult: ""
    // fprintd's d-bus path for the reader, for what its tools do not print
    property string devicePath: ""

    readonly property var free: root.fingers.filter((f) => {
        return root.enrolled.indexOf(f) < 0;
    })
    readonly property bool busy: root.enrolling !== "" || root.removing || root.testing !== ""

    function fingerName(f) {
        switch (f) {
        case "right-thumb":
            return I18n.tr("Right thumb");
        case "right-index-finger":
            return I18n.tr("Right index finger");
        case "right-middle-finger":
            return I18n.tr("Right middle finger");
        case "right-ring-finger":
            return I18n.tr("Right ring finger");
        case "right-little-finger":
            return I18n.tr("Right little finger");
        case "left-thumb":
            return I18n.tr("Left thumb");
        case "left-index-finger":
            return I18n.tr("Left index finger");
        case "left-middle-finger":
            return I18n.tr("Left middle finger");
        case "left-ring-finger":
            return I18n.tr("Left ring finger");
        case "left-little-finger":
            return I18n.tr("Left little finger");
        }
        return f;
    }

    function refresh() {
        if (!listProc.running)
            listProc.running = true;

    }

    function enroll(finger) {
        if (root.busy || root.fingers.indexOf(finger) < 0)
            return ;

        root.lastError = "";
        root.hint = "";
        root.stagesDone = 0;
        root.enrolling = finger;
        enrollProc.finished = false;
        enrollProc.failure = "";
        enrollProc.command = ["stdbuf", "-oL", "fprintd-enroll", "-f", finger, root.user];
        enrollProc.running = true;
    }

    // ending fprintd-enroll drops its claim on the reader, which stops the enrolment
    function cancelEnroll() {
        root.enrolling = "";
        if (enrollProc.running)
            enrollProc.running = false;

    }

    function remove(finger) {
        if (root.busy)
            return ;

        root.lastError = "";
        root.removing = true;
        deleteProc.command = ["fprintd-delete", root.user, "-f", finger];
        deleteProc.running = true;
    }

    // checks a finger against its enrolled print; verifying needs no password
    function test(finger) {
        if (root.busy || root.enrolled.indexOf(finger) < 0)
            return ;

        root.lastError = "";
        root.hint = "";
        root.testResult = "";
        root.testing = finger;
        verifyProc.command = ["stdbuf", "-oL", "fprintd-verify", "-f", finger, root.user];
        verifyProc.running = true;
        testTimeout.restart();
    }

    function cancelTest() {
        root.testing = "";
        if (verifyProc.running)
            verifyProc.running = false;

    }

    // a touch that did not take is a request to try again, not a failure.
    // enrolling and verifying name these the same past their prefix
    function retryHint(result) {
        switch (result.replace(/^(enroll|verify)-/, "")) {
        case "retry-scan":
            return I18n.tr("That touch didn't read. Try again.");
        case "swipe-too-short":
            return I18n.tr("Too short. Swipe again more slowly.");
        case "finger-not-centered":
            return I18n.tr("Put your finger in the middle of the reader.");
        case "remove-and-retry":
            return I18n.tr("Lift your finger and touch the reader again.");
        }
        return "";
    }

    function failureText(result) {
        switch (result) {
        case "enroll-duplicate":
            return I18n.tr("That fingerprint is already enrolled.");
        case "enroll-data-full":
            return I18n.tr("The reader has no room for another fingerprint. Remove one first.");
        case "enroll-disconnected":
            return I18n.tr("The reader was disconnected.");
        }
        return I18n.tr("The fingerprint could not be enrolled.");
    }

    // a polkit refusal or a reader another program holds comes back as a d-bus
    // error name on stderr; say which, rather than a bare failure
    function errorText(stderr, fallback) {
        if (stderr.indexOf("PermissionDenied") >= 0)
            return I18n.tr("Not allowed: the password prompt was cancelled or refused.");

        if (stderr.indexOf("AlreadyInUse") >= 0)
            return I18n.tr("The reader is busy. Unlock or close what is using it, then try again.");

        if (stderr.indexOf("NoSuchDevice") >= 0 || stderr.indexOf("No devices available") >= 0)
            return I18n.tr("No fingerprint reader was found.");

        var line = stderr.trim().split("\n").pop();
        return line !== "" ? line : fallback;
    }

    Component.onCompleted: root.refresh()

    // a test left waiting would keep the reader from the lock screen
    Timer {
        id: testTimeout

        interval: 30000
        onTriggered: {
            root.cancelTest();
            root.testResult = "error";
            root.lastError = I18n.tr("Nothing touched the reader, so the test stopped.");
        }
    }

    Process {
        id: verifyProc

        onExited: (code) => {
            testTimeout.stop();
            var finger = root.testing;
            root.testing = "";
            root.hint = "";
            // finger is "" once cancelled: a stop asked for is not an error
            if (finger !== "" && root.testResult === "") {
                root.testResult = "error";
                root.lastError = root.errorText(verifyErr.text, I18n.tr("The fingerprint could not be tested."));
            }
        }

        stdout: SplitParser {
            onRead: (line) => {
                var m = /^Verify result: (\S+)/.exec(line.trim());
                if (!m)
                    return ;

                var result = m[1];
                if (result === "verify-match")
                    root.testResult = "match";
                else if (result === "verify-no-match")
                    root.testResult = "no-match";
                else if (root.retryHint(result) !== "")
                    root.hint = root.retryHint(result);
            }
        }

        stderr: StdioCollector {
            id: verifyErr
        }

    }

    Process {
        id: listProc

        command: ["fprintd-list", root.user]

        stdout: StdioCollector {
            onStreamFinished: {
                var text = this.text;
                var found = /found (\d+) devices/.exec(text);
                root.available = found !== null && parseInt(found[1]) > 0;
                var path = /Device at (\S+)/.exec(text);
                root.devicePath = path ? path[1] : "";
                // only once the path is in: a run started by a binding on it
                // could go before the command had it
                if (root.stagesTotal === 0 && root.devicePath !== "" && !stagesProc.running)
                    stagesProc.running = true;

                var out = [];
                var re = /^ - #\d+: (\S+)$/gm;
                var m;
                while ((m = re.exec(text)) !== null) {
                    out.push(m[1]);
                }
                root.enrolled = out;
            }
        }

    }

    Process {
        id: enrollProc

        property bool finished: false
        property string failure: ""

        onExited: (code) => {
            var finger = root.enrolling;
            root.enrolling = "";
            root.hint = "";
            // finger is "" once cancelled: a stop asked for is not an error
            if (!enrollProc.finished && finger !== "")
                root.lastError = enrollProc.failure !== "" ? enrollProc.failure : root.errorText(enrollErr.text, I18n.tr("The fingerprint could not be enrolled."));

            root.refresh();
        }

        stdout: SplitParser {
            onRead: (line) => {
                var m = /^Enroll result: (\S+)/.exec(line.trim());
                if (!m)
                    return ;

                var result = m[1];
                if (result === "enroll-stage-passed") {
                    root.stagesDone += 1;
                    root.hint = "";
                } else if (result === "enroll-completed") {
                    root.stagesDone = Math.max(root.stagesDone, root.stagesTotal);
                    enrollProc.finished = true;
                } else if (root.retryHint(result) !== "") {
                    root.hint = root.retryHint(result);
                } else {
                    enrollProc.failure = root.failureText(result);
                }
            }
        }

        stderr: StdioCollector {
            id: enrollErr
        }

    }

    // how many touches an enrolment takes, for the progress; fprintd-enroll
    // does not print it
    Process {
        id: stagesProc

        command: ["busctl", "--system", "get-property", "net.reactivated.Fprint", root.devicePath, "net.reactivated.Fprint.Device", "num-enroll-stages"]

        stdout: StdioCollector {
            onStreamFinished: {
                var m = /^i (\d+)/.exec(this.text.trim());
                root.stagesTotal = m ? parseInt(m[1]) : 0;
            }
        }

    }

    Process {
        id: deleteProc

        onExited: (code) => {
            root.removing = false;
            if (code !== 0)
                root.lastError = root.errorText(deleteErr.text, I18n.tr("The fingerprint could not be removed."));

            root.refresh();
        }

        stderr: StdioCollector {
            id: deleteErr
        }

    }

}
