import QtQuick
import qs

SettingCard {
    title: I18n.tr("POWER SOURCE")
    visible: Idle.hasBattery
    SettingRow {
        title: I18n.tr("Separate times on mains power")
        description: I18n.tr("The existing times apply on battery. Set different times below for mains power.")
        resetKey: "idleSeparatePower"
        M3Switch {
            checked: Prefs.idleSeparatePower
            onToggled: value => Prefs.idleSeparatePower = value
        }
    }
    Repeater {
        model: [
            {
                key: "idleAcDimAfter",
                title: I18n.tr("Dim after"),
                enabled: Prefs.idleDim && Idle.hasBacklight
            },
            {
                key: "idleAcLockAfter",
                title: I18n.tr("Lock after"),
                enabled: Prefs.idleLock
            },
            {
                key: "idleAcScreenOffAfter",
                title: I18n.tr("Screen off after"),
                enabled: Prefs.idleScreenOff
            },
            {
                key: "idleAcSuspendAfter",
                title: I18n.tr("Suspend after"),
                enabled: Prefs.idleSuspend && Prefs.idleSuspendOnAc
            }
        ]
        SettingRow {
            required property var modelData
            visible: Prefs.idleSeparatePower
            title: modelData.title
            enabled: modelData.enabled
            resetKey: modelData.key
            stacked: true
            M3Slider {
                width: parent.width
                enabled: modelData.enabled
                from: 0
                to: Idle.steps.length - 1
                stepSize: 1
                stepLabels: Idle.stepLabels
                value: Idle.stepIndex(Prefs[modelData.key])
                onMoved: value => Prefs[modelData.key] = Idle.stepAt(value)
            }
        }
    }
}
