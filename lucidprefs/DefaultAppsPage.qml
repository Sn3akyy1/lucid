import QtQuick
import qs

Column {
    id: page
    spacing: Theme.dp(26)
    readonly property var labels: ({
            "browser": I18n.tr("Web browser"),
            "files": I18n.tr("File manager"),
            "text": I18n.tr("Text editor"),
            "pdf": I18n.tr("PDF viewer"),
            "images": I18n.tr("Image viewer"),
            "video": I18n.tr("Video player"),
            "audio": I18n.tr("Audio player")
        })
    Component.onCompleted: DesktopSettings.request(["applications", "list"])

    SettingCard {
        title: I18n.tr("DEFAULT APPLICATIONS")
        Repeater {
            model: DesktopSettings.roles
            SettingRow {
                required property var modelData
                title: page.labels[modelData.id]
                description: modelData.choices.length ? "" : I18n.tr("No compatible application installed")
                warning: DesktopSettings.error
                M3Dropdown {
                    options: modelData.choices
                    current: modelData.current
                    enabled: !DesktopSettings.busy && modelData.choices.length > 0
                    onChosen: key => DesktopSettings.request(["applications", "set", modelData.id, key])
                }
            }
        }
    }
}
