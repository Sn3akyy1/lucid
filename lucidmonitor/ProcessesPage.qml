import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs
import qs.lucidui

ColumnLayout {
    id: page
    required property var app
    spacing: Theme.dp(12)
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.dp(10)
        LText {
            text: I18n.tr("%1 processes", page.app.rows.length)
            role: "titleMedium"
        }
        Item {
            Layout.fillWidth: true
        }
        Button {
            text: page.app.mineOnly ? I18n.tr("My processes") : I18n.tr("All processes")
            icon: "person"
            variant: "tonal"
            checkable: true
            checked: page.app.mineOnly
            onClicked: page.app.mineOnly = !page.app.mineOnly
        }
        TextField {
            id: search
            variant: "search"
            placeholder: I18n.tr("Search name, PID, user or command…")
            Layout.preferredWidth: Theme.dp(290)
            text: page.app.query
            onTextEdited: page.app.query = text
            Component.onCompleted: page.app.searchInput = input
            Component.onDestruction: if (page.app.searchInput === input)
                page.app.searchInput = null
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Theme.dp(160)
        radius: Theme.rad(18)
        color: Theme.bgSunken
        clip: true
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.dp(8)
            spacing: 0
            RowLayout {
                Layout.fillWidth: true
                Layout.rightMargin: Theme.dp(12)
                spacing: 0
                Repeater {
                    model: [
                        {
                            key: "name",
                            label: I18n.tr("Process"),
                            width: 0
                        },
                        {
                            key: "pid",
                            label: "PID" // i18n-skip
                            ,
                            width: 70
                        },
                        {
                            key: "user",
                            label: I18n.tr("User"),
                            width: 90
                        },
                        {
                            key: "cpu",
                            label: "CPU" // i18n-skip
                            ,
                            width: 82
                        },
                        {
                            key: "memory",
                            label: I18n.tr("Memory"),
                            width: 102
                        },
                        {
                            key: "readRate",
                            label: I18n.tr("Read/s"),
                            width: 95
                        },
                        {
                            key: "writeRate",
                            label: I18n.tr("Write/s"),
                            width: 95
                        },
                        {
                            key: "state",
                            label: I18n.tr("State"),
                            width: 88
                        }
                    ]
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: modelData.width === 0
                        Layout.preferredWidth: Theme.dp(modelData.width)
                        Layout.preferredHeight: Theme.dp(42)
                        LText {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.dp(10)
                            role: "labelMedium"
                            color: page.app.sortKey === modelData.key ? Theme.primary : Theme.subtext
                            text: modelData.label + (page.app.sortKey === modelData.key ? (page.app.descending ? " ↓" : " ↑") : "")
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.app.sort(modelData.key)
                        }
                    }
                }
            }
            ListView {
                id: processList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: page.app.processModel
                boundsBehavior: Flickable.StopAtBounds
                reuseItems: true
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                delegate: Rectangle {
                    id: processRow
                    required property var model
                    required property int index
                    width: processList.width - Theme.dp(12)
                    height: Theme.dp(43)
                    radius: Theme.rad(9)
                    color: page.app.identity(page.app.selected, model) ? Theme.primaryContainer : rowMouse.containsMouse ? Theme.surfaceHigh : "transparent"
                    RowLayout {
                        anchors.fill: parent
                        spacing: 0
                        LText {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            leftPadding: Theme.dp(10)
                            rightPadding: Theme.dp(8)
                            text: processRow.model.name
                            role: "bodyMedium"
                            elide: Text.ElideRight
                        }
                        Repeater {
                            model: [
                                {
                                    text: String(processRow.model.pid),
                                    width: 70
                                },
                                {
                                    text: processRow.model.user,
                                    width: 90
                                },
                                {
                                    text: page.app.number(processRow.model.cpu, 1) + "%",
                                    width: 82
                                },
                                {
                                    text: page.app.bytes(processRow.model.memory),
                                    width: 102
                                },
                                {
                                    text: page.app.rate(processRow.model.readRate),
                                    width: 95
                                },
                                {
                                    text: page.app.rate(processRow.model.writeRate),
                                    width: 95
                                },
                                {
                                    text: page.app.stateName(processRow.model.state),
                                    width: 88
                                }
                            ]
                            delegate: LText {
                                required property var modelData
                                Layout.preferredWidth: Theme.dp(modelData.width)
                                Layout.fillHeight: true
                                leftPadding: Theme.dp(10)
                                rightPadding: Theme.dp(4)
                                text: modelData.text
                                role: "bodySmall"
                                tabular: true
                                elide: Text.ElideRight
                                color: Theme.subtext
                            }
                        }
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: page.app.select(page.app.rows[processRow.index])
                        onDoubleClicked: {
                            page.app.select(page.app.rows[processRow.index]);
                            page.app.detailsOpen = !page.app.detailsOpen;
                        }
                    }
                }
                LText {
                    anchors.centerIn: parent
                    visible: processList.count === 0
                    text: page.app.ready ? I18n.tr("No matching processes.") : I18n.tr("Reading processes…")
                    color: Theme.subtext
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.dp(8)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.dp(3)
            LText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                role: "labelLarge"
                text: page.app.selected ? page.app.selected.name + " · PID " + page.app.selected.pid + " · " + page.app.selected.user : I18n.tr("Select a process to inspect it") // i18n-skip
            }
            LText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                role: "bodySmall"
                color: Theme.subtext
                text: page.app.selected ? page.app.selected.command.replace(/\s+/g, " ") : I18n.tr("Process CPU is per logical core and can exceed 100%.")
            }
        }
        Button {
            text: I18n.tr("Details")
            icon: "info"
            variant: "text"
            disabled: !page.app.selected
            onClicked: page.app.detailsOpen = !page.app.detailsOpen
        }
        Button {
            text: I18n.tr("End process")
            icon: "stop"
            variant: "tonal"
            danger: true
            disabled: !page.app.canEnd
            onClicked: page.app.askEnd(false)
        }
        Button {
            text: I18n.tr("Force quit")
            variant: "text"
            danger: true
            disabled: !page.app.canEnd
            onClicked: page.app.askEnd(true)
        }
    }
    Rectangle {
        visible: page.app.selected !== null && page.app.detailsOpen
        Layout.fillWidth: true
        Layout.preferredHeight: Theme.dp(222)
        color: Theme.surfaceLow
        radius: Theme.rad(18)
        Controls.ScrollView {
            id: detailScroll
            anchors.fill: parent
            anchors.margins: Theme.dp(16)
            contentWidth: availableWidth
            clip: true
            ColumnLayout {
                width: detailScroll.availableWidth
                spacing: Theme.dp(10)
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: Theme.dp(24)
                    rowSpacing: Theme.dp(10)
                    Repeater {
                        model: page.app.selected ? [
                            {
                                label: I18n.tr("Parent PID"),
                                value: String(page.app.selected.parent)
                            },
                            {
                                label: I18n.tr("Threads"),
                                value: String(page.app.selected.threads)
                            },
                            {
                                label: I18n.tr("State"),
                                value: page.app.stateName(page.app.selected.state)
                            },
                            {
                                label: I18n.tr("Running for"),
                                value: page.app.duration(page.app.selected.elapsed)
                            },
                            {
                                label: I18n.tr("CPU time"),
                                value: page.app.duration(page.app.selected.cpuTime)
                            },
                            {
                                label: I18n.tr("Nice / priority"),
                                value: page.app.selected.nice + " / " + page.app.selected.priority
                            },
                            {
                                label: I18n.tr("Resident memory"),
                                value: page.app.bytes(page.app.selected.memory)
                            },
                            {
                                label: I18n.tr("Virtual memory"),
                                value: page.app.bytes(page.app.selected.virtual)
                            },
                            {
                                label: I18n.tr("Open files"),
                                value: page.app.details.files !== null && page.app.details.files !== undefined ? String(page.app.details.files) : "—"
                            }
                        ] : []
                        delegate: InfoRow {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            label: modelData.label
                            value: modelData.value
                        }
                    }
                }
                Repeater {
                    model: [
                        {
                            label: I18n.tr("Command"),
                            value: page.app.selected ? page.app.selected.command : ""
                        },
                        {
                            label: I18n.tr("Executable"),
                            value: page.app.details.exe || "—"
                        },
                        {
                            label: I18n.tr("Working directory"),
                            value: page.app.details.cwd || "—"
                        },
                        {
                            label: I18n.tr("Control group"),
                            value: page.app.details.cgroup || "—"
                        }
                    ]
                    delegate: ColumnLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Theme.dp(2)
                        LText {
                            text: modelData.label
                            role: "labelSmall"
                            color: Theme.subtext
                        }
                        TextEdit {
                            text: modelData.value
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.WrapAnywhere
                            Layout.fillWidth: true
                            color: Theme.text
                            selectionColor: Theme.primaryContainer
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.typeSize("bodySmall")
                        }
                    }
                }
                LText {
                    visible: page.app.details.error !== undefined
                    text: I18n.tr("Some details are unavailable because the process exited or access was denied.")
                    color: Theme.subtext
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    role: "bodySmall"
                }
            }
        }
    }
}
