import QtQuick
import Quickshell
import qs

SettingCard {
    id: card
    title: I18n.tr("INSTANT REPLAY")
    property string output: Quickshell.screens.length ? Quickshell.screens[0].name : ""

    SettingRow {
        title: I18n.tr("Replay recording")
        description: I18n.tr("Keeps the last moments in memory while enabled. Requires gpu-screen-recorder. Stops when Lucid exits.")
        warning: Replay.lastError
        M3Button {
            text: Replay.active ? I18n.tr("Stop") : I18n.tr("Start")
            enabled: Replay.state !== "stopping" && Replay.state !== "starting" && card.output !== "" && !Capture.active
            onClicked: Replay.active ? Replay.stop() : Replay.start(card.output)
        }
        M3Button {
            text: I18n.tr("Save replay")
            enabled: Replay.ready
            onClicked: Replay.save()
        }
    }
    SettingRow {
        title: I18n.tr("Display")
        M3Dropdown {
            options: Quickshell.screens.map(screen => ({
                        key: screen.name,
                        label: screen.name
                    }))
            current: card.output
            enabled: !Replay.active
            onChosen: key => card.output = key
        }
    }
    SettingRow {
        title: I18n.tr("Replay length")
        resetKey: "replaySeconds"
        stacked: true
        M3Slider {
            width: parent.width
            from: 30
            to: 120
            stepSize: 30
            suffix: I18n.tr(" s")
            value: Prefs.replaySeconds
            enabled: !Replay.active
            onMoved: value => Prefs.replaySeconds = value
        }
    }
    SettingRow {
        title: I18n.tr("Frame rate")
        resetKey: "replayFps"
        M3Dropdown {
            options: [
                {
                    key: "30",
                    label: String("30 FPS")
                },
                {
                    key: "60",
                    label: String("60 FPS")
                }
            ]
            current: String(Prefs.replayFps)
            enabled: !Replay.active
            onChosen: key => Prefs.replayFps = Number(key)
        }
    }
    SettingRow {
        title: I18n.tr("System audio")
        resetKey: "replayAudio"
        M3Switch {
            checked: Prefs.replayAudio
            enabled: !Replay.active
            onToggled: value => Prefs.replayAudio = value
        }
    }
    SettingRow {
        title: I18n.tr("Save shortcut")
        description: String("qs ipc call replay save")
        showDivider: false
    }
}
