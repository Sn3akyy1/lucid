import QtQuick
import Quickshell
import Quickshell.Io
import qs

SettingCard {
    id: card
    title: I18n.tr("CODING AGENTS")
    property string result: ""
    SettingRow {
        title: I18n.tr("Notify when an agent finishes")
        description: I18n.tr("Connect Codex and Claude Code to desktop notifications. Existing settings are backed up. Restart the agents afterwards.")
        warning: card.result
        M3Button {
            text: I18n.tr("Set up notifications")
            enabled: !setup.running
            onClicked: setup.running = true
        }
    }
    Process {
        id: setup
        command: ["python3", Qt.resolvedUrl("agentnotify.py").toString().replace("file://", ""), "setup"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const response = JSON.parse(text);
                    card.result = response.ok ? I18n.tr("Configured. Restart Codex and Claude Code to apply.") : response.error;
                } catch (e) {
                    card.result = String(e);
                }
            }
        }
    }
}
