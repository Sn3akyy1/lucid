import QtQuick
import qs
import qs.lucidui

// enrolling or testing one finger, from the first touch to how it went. it opens
// itself when either starts, so the page only has to start them
Item {
    id: dialog

    property bool shown: false
    property string mode: "enroll" // "enroll" | "test"
    property string finger: ""

    readonly property bool running: dialog.mode === "enroll" ? Fingerprints.enrolling === dialog.finger : Fingerprints.testing === dialog.finger
    readonly property bool succeeded: !dialog.running && (dialog.mode === "enroll" ? Fingerprints.lastError === "" : Fingerprints.testResult === "match")
    readonly property bool failed: !dialog.running && !dialog.succeeded
    readonly property color tone: dialog.succeeded ? Theme.success : (dialog.failed ? Theme.error : Theme.primary)
    readonly property string status: {
        if (dialog.running) {
            if (Fingerprints.hint !== "")
                return Fingerprints.hint;

            if (dialog.mode === "test")
                return I18n.tr("Touch the reader with this finger.");

            return Fingerprints.stagesTotal > 0 ? I18n.tr("Touch the reader · %1/%2", Fingerprints.stagesDone, Fingerprints.stagesTotal) : I18n.tr("Touch the reader.");
        }
        if (dialog.succeeded)
            return dialog.mode === "enroll" ? I18n.tr("Added. It can now unlock the screen.") : I18n.tr("Recognised.");

        if (dialog.mode === "test" && Fingerprints.testResult === "no-match")
            return I18n.tr("Not recognised.");

        return Fingerprints.lastError;
    }

    function open(mode, finger) {
        dialog.mode = mode;
        dialog.finger = finger;
        dialog.shown = true;
    }

    function retry() {
        if (dialog.mode === "enroll")
            Fingerprints.enroll(dialog.finger);
        else
            Fingerprints.test(dialog.finger);
    }

    // what went wrong was said here, so it is not said again on the page
    function dismiss() {
        if (dialog.mode === "enroll")
            Fingerprints.cancelEnroll();
        else
            Fingerprints.cancelTest();
        Fingerprints.lastError = "";
        dialog.shown = false;
    }

    anchors.fill: parent
    visible: dialog.opacity > 0.01
    opacity: dialog.shown ? 1 : 0

    Connections {
        function onEnrollingChanged() {
            if (Fingerprints.enrolling !== "")
                dialog.open("enroll", Fingerprints.enrolling);

        }

        function onTestingChanged() {
            if (Fingerprints.testing !== "")
                dialog.open("test", Fingerprints.testing);

        }

        target: Fingerprints
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.cShadow, 0.55)

        // a stray click must not throw away an enrolment half done
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (!dialog.running)
                    dialog.dismiss();

            }
        }

    }

    Rectangle {
        id: card

        anchors.centerIn: parent
        width: Math.min(Theme.dp(320), dialog.width - Theme.dp(64))
        height: cardCol.implicitHeight + Theme.dp(48)
        radius: Theme.shapeXl
        color: Theme.bgHigh
        scale: dialog.shown ? 1 : 0.88
        opacity: dialog.shown ? 1 : 0

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: cardCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Theme.dp(24)
            spacing: Theme.dp(16)

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Fingerprints.fingerName(dialog.finger)
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontHeadlineSm
                font.variableAxes: Theme.axes(Theme.fontHeadlineSm, 520, 0)
                font.weight: Font.Medium
                wrapMode: Text.WordWrap
            }

            // the mark, ringed by how much of the finger the reader has so far
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Theme.dp(112)
                height: Theme.dp(112)

                CircularProgress {
                    anchors.fill: parent
                    thickness: Theme.dp(6)
                    // the wave says it is still going; a result is a plain ring
                    wavy: dialog.running
                    color: dialog.tone
                    value: {
                        if (!dialog.running)
                            return 1;

                        if (dialog.mode === "enroll" && Fingerprints.stagesTotal > 0)
                            return Fingerprints.stagesDone / Fingerprints.stagesTotal;

                        return 0;
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.dp(84)
                    height: Theme.dp(84)
                    radius: width / 2
                    color: Theme.alpha(dialog.tone, 0.16)

                    Icon {
                        id: mark

                        anchors.centerIn: parent
                        name: dialog.succeeded ? "check" : "fingerprint"
                        size: Theme.dp(46)
                        fill: 1
                        color: dialog.tone

                        // breathes while it waits for a finger
                        SequentialAnimation on opacity {
                            running: dialog.shown && dialog.running
                            loops: Animation.Infinite
                            alwaysRunToEnd: true

                            NumberAnimation {
                                to: 0.45
                                duration: Theme.ms(900)
                                easing.type: Easing.InOutSine
                            }

                            NumberAnimation {
                                to: 1
                                duration: Theme.ms(900)
                                easing.type: Easing.InOutSine
                            }

                        }

                    }

                }

            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: dialog.status
                color: dialog.failed || (dialog.running && Fingerprints.hint !== "") ? Theme.error : Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontTitleMd
                font.variableAxes: Theme.axes(Theme.fontTitleMd, 520, 0)
                font.weight: Font.Medium
                wrapMode: Text.WordWrap
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.dp(8)

                M3Button {
                    text: dialog.running ? I18n.tr("Cancel") : I18n.tr("Close")
                    variant: "text"
                    visible: dialog.running || dialog.failed || dialog.mode === "test"
                    onClicked: dialog.dismiss()
                }

                M3Button {
                    text: dialog.mode === "test" && dialog.succeeded ? I18n.tr("Test again") : I18n.tr("Try again")
                    visible: !dialog.running && (dialog.failed || dialog.mode === "test")
                    onClicked: dialog.retry()
                }

                M3Button {
                    text: I18n.tr("Done")
                    variant: "filled"
                    visible: dialog.mode === "enroll" && dialog.succeeded
                    onClicked: dialog.dismiss()
                }

            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durMedium
                easing.type: Theme.easeEmphasized
                easing.overshoot: Theme.emphasizedOvershoot
            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durShort
            }

        }

    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durShort
            easing.type: Theme.easeStandard
        }

    }

}
