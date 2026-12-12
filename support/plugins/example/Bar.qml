import QtQuick
import qs

Text {
    text: I18n.tr("About system")
    color: Theme.text
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontLabelLg
    verticalAlignment: Text.AlignVCenter

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Prefs.settingsRequested("systeminfo")
    }
}
