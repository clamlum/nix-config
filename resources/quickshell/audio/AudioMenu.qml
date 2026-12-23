pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"
import "../components"
import "../services" as Services

FocusScope {
    id: root

    readonly property var activeItems: {
        if (Services.Audio.activeTab === "outputs")
            return Services.Audio.outputs
        if (Services.Audio.activeTab === "inputs")
            return Services.Audio.inputs
        return Services.Audio.clients
    }

    readonly property string activeKind: {
        if (Services.Audio.activeTab === "outputs")
            return "output"
        if (Services.Audio.activeTab === "inputs")
            return "input"
        return "client"
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            Services.Audio.closeMenu()
            event.accepted = true
        } else if (event.key === Qt.Key_Tab) {
            Services.Audio.cycleTab(1)
            event.accepted = true
        } else if (event.key === Qt.Key_Backtab) {
            Services.Audio.cycleTab(-1)
            event.accepted = true
        }
    }

    MenuPanel {
        id: panel
        title: "Audio"
        panelWidth: Config.audioMenuWidth
        minHeight: 180
        desiredHeight: 24
            + panel.headerImplicitHeight
            + 10 + 1
            + 10 + tabRow.implicitHeight
            + 10 + (root.activeItems.length === 0 ? 112 : Math.max(82, Math.min(420, nodeList.contentHeight)))

        onCloseRequested: Services.Audio.closeMenu()

        headerActionsData: [
            ActionButton {
                visible: Services.Audio.defaultSink !== null
                icon: Services.Audio.sinkMuted ? "󰖁" : ""
                iconSize: 13
                text: Services.Audio.sinkMuted ? "Muted" : `${Services.Audio.sinkLevel}%`
                active: Services.Audio.sinkMuted
                onClicked: Services.Audio.toggleMute(Services.Audio.defaultSink)
            },
            IconButton {
                visible: Services.Audio.defaultSource !== null
                icon: Services.Audio.sourceMuted ? "" : ""
                iconSize: 13
                buttonWidth: 26
                buttonHeight: 24
                active: Services.Audio.sourceMuted
                onClicked: Services.Audio.toggleMute(Services.Audio.defaultSource)
            }
        ]

        // 3-tab switcher: Clients / Outputs / Inputs
        RowLayout {
            id: tabRow
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: [
                    { id: "clients", label: "Clients", count: Services.Audio.clients.length },
                    { id: "outputs", label: "Outputs", count: Services.Audio.outputs.length },
                    { id: "inputs", label: "Inputs", count: Services.Audio.inputs.length }
                ]

                delegate: Rectangle {
                    id: tabDelegate
                    required property var modelData
                    readonly property bool isCurrent: Services.Audio.activeTab === modelData.id

                    Layout.fillWidth: true
                    implicitHeight: 30
                    Layout.preferredHeight: 30
                    radius: 0
                    color: isCurrent
                        ? Theme.surfaceHover
                        : (tabMouse.containsMouse ? Theme.surface : Theme.background)
                    border.width: isCurrent ? 2 : 1
                    border.color: isCurrent
                        ? Theme.primary
                        : (tabMouse.containsMouse ? Theme.secondary : Theme.muted)

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: tabDelegate.modelData.label
                            color: tabDelegate.isCurrent ? Theme.text : Theme.textSecondary
                            font {
                                family: Theme.font
                                pixelSize: 11
                                bold: tabDelegate.isCurrent
                            }
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: `(${tabDelegate.modelData.count})`
                            color: tabDelegate.isCurrent ? Theme.primary : Theme.inactive
                            font {
                                family: Theme.font
                                pixelSize: 10
                                bold: tabDelegate.isCurrent
                            }
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Services.Audio.setTab(tabDelegate.modelData.id)
                    }
                }
            }
        }

        // Node list or empty state
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: nodeList
                anchors.fill: parent
                spacing: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.activeItems
                visible: root.activeItems.length > 0

                delegate: AudioNodeItem {
                    required property var modelData
                    node: modelData
                    kind: root.activeKind
                    cardWidth: nodeList.width
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 8
                visible: root.activeItems.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Services.Audio.activeTab === "inputs" ? "" : ""
                    color: Theme.inactive
                    font {
                        family: Theme.font
                        pixelSize: 28
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: {
                        if (Services.Audio.activeTab === "outputs")
                            return "No audio outputs found"
                        if (Services.Audio.activeTab === "inputs")
                            return "No audio inputs found"
                        return "No active audio clients"
                    }
                    color: Theme.textSecondary
                    font {
                        family: Theme.font
                        pixelSize: 12
                    }
                }
            }
        }
    }
}
