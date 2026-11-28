import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// the always-on display over the desktop: a dark surface on every screen
// while it dozes. a lock draws the face itself, so these step aside under one
Scope {
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData

            screen: win.modelData
            visible: !Lockscreen.locked && (Aod.dozing || face.k > 0)
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "lucid-aod"
            WlrLayershell.keyboardFocus: Aod.dozing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // awake and fading, it lets every click through to what it uncovers
            mask: Aod.dozing ? null : passThrough

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            onVisibleChanged: {
                if (win.visible)
                    focusLater.restart();

            }

            Region {
                id: passThrough
            }

            // the layer only takes the keyboard once it is mapped
            Timer {
                id: focusLater

                interval: 40
                onTriggered: keys.forceActiveFocus()
            }

            // a key wakes it and goes no further
            Item {
                id: keys

                anchors.fill: parent
                focus: true
                Keys.onPressed: (event) => {
                    event.accepted = true;
                    Aod.poke("key");
                }
            }

            AodFace {
                id: face

                anchors.fill: parent
                primary: !Monitors.mainScreen || win.modelData === Monitors.mainScreen
            }

        }

    }

}
