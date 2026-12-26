import QtQuick
import qs

BarPill {
    id: root
    readonly property var entries: Extensions.enabled.filter(plugin => plugin.bar)
    shown: Prefs.showExtensions && root.entries.length > 0
    compactWidth: Math.ceil(items.implicitWidth) + Theme.dp(16)
    compactInteractive: false
    opensOnHover: false

    compactContent: Row {
        id: items
        anchors.centerIn: parent
        spacing: Theme.dp(8)
        Repeater {
            model: root.entries
            Loader {
                required property var modelData
                source: modelData.bar
                height: root.compactHeight - Theme.dp(8)
            }
        }
    }
}
