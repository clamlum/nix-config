import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../services" as Services

Scope {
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

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: menuWindow
            required property var modelData

            readonly property bool targeted: Services.Audio.isMenuScreen(modelData.name)
            readonly property bool barAtBottom: Config.barPosition === "bottom"
            readonly property int topGap: 12
            readonly property int bottomGap: 12
            readonly property int maxPanelHeight: Math.max(240, Math.min(640, height - topGap - bottomGap))

            screen: modelData
            visible: targeted && Services.Audio.menuOpen

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.top: Config.barPosition === "top" ? Theme.barHeight : 0
            margins.bottom: Config.barPosition === "bottom" ? Theme.barHeight : 0

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:audio-menu"
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            onVisibleChanged: {
                if (visible) {
                    keyScope.forceActiveFocus()
                }
            }

            FocusScope {
                id: keyScope
                anchors.fill: parent
                focus: true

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

                // Transparent click-outside backdrop
                MouseArea {
                    anchors.fill: parent
                    onClicked: Services.Audio.closeMenu()
                }

                // Audio menu panel
                Rectangle {
                    id: panel

                    readonly property int listDesiredHeight: {
                        if (root.activeItems.length === 0)
                            return 112
                        return Math.max(82, Math.min(420, nodeList.contentHeight))
                    }

                    readonly property int desiredHeight:
                        24
                        + headerRow.implicitHeight
                        + 10 + 1
                        + 10 + tabRow.implicitHeight
                        + 10 + listDesiredHeight

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.bottom: menuWindow.barAtBottom ? parent.bottom : undefined
                    anchors.bottomMargin: menuWindow.bottomGap
                    anchors.top: menuWindow.barAtBottom ? undefined : parent.top
                    anchors.topMargin: menuWindow.topGap

                    width: Config.audioMenuWidth
                    height: Math.min(menuWindow.maxPanelHeight, Math.max(180, desiredHeight))

                    radius: 0
                    color: Theme.background
                    border.width: 2
                    border.color: Theme.secondary

                    // Swallow clicks inside the panel so backdrop does not close it
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Header bar
                        RowLayout {
                            id: headerRow
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Audio"
                                color: Theme.text
                                font {
                                    family: Theme.font
                                    pixelSize: 14
                                    bold: true
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Default output mute toggle
                            Rectangle {
                                visible: Services.Audio.defaultSink !== null
                                implicitWidth: sinkMuteRow.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                color: Services.Audio.sinkMuted
                                    ? Theme.secondary
                                    : (sinkMuteMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: Services.Audio.sinkMuted
                                    ? Theme.secondary
                                    : (sinkMuteMouse.containsMouse ? Theme.primary : Theme.muted)

                                Row {
                                    id: sinkMuteRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: Services.Audio.sinkMuted ? "󰖁" : ""
                                        color: Services.Audio.sinkMuted ? Theme.background : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 13
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: Services.Audio.sinkMuted ? "Muted" : `${Services.Audio.sinkLevel}%`
                                        color: Services.Audio.sinkMuted ? Theme.background : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                            bold: true
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: sinkMuteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Audio.toggleMute(Services.Audio.defaultSink)
                                }
                            }

                            // Default mic mute toggle
                            Rectangle {
                                visible: Services.Audio.defaultSource !== null
                                Layout.preferredWidth: 26
                                Layout.preferredHeight: 24
                                radius: 0
                                color: Services.Audio.sourceMuted
                                    ? Theme.secondary
                                    : (micMuteMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: Services.Audio.sourceMuted
                                    ? Theme.secondary
                                    : (micMuteMouse.containsMouse ? Theme.primary : Theme.muted)

                                Text {
                                    anchors.centerIn: parent
                                    text: Services.Audio.sourceMuted ? "" : ""
                                    color: Services.Audio.sourceMuted ? Theme.background : Theme.text
                                    font {
                                        family: Theme.font
                                        pixelSize: 13
                                    }
                                }

                                MouseArea {
                                    id: micMuteMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Audio.toggleMute(Services.Audio.defaultSource)
                                }
                            }

                            // Close button
                            Item {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 24

                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: closeMenuMouse.containsMouse ? Theme.text : Theme.textSecondary
                                    font {
                                        family: Theme.font
                                        pixelSize: 16
                                        bold: true
                                    }
                                }

                                MouseArea {
                                    id: closeMenuMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Audio.closeMenu()
                                }
                            }
                        }

                        // Divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.muted
                        }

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
                                            text: modelData.label
                                            color: isCurrent ? Theme.text : Theme.textSecondary
                                            font {
                                                family: Theme.font
                                                pixelSize: 11
                                                bold: isCurrent
                                            }
                                            anchors.verticalCenter: parent.verticalCenter
                                        }

                                        Text {
                                            text: `(${modelData.count})`
                                            color: isCurrent ? Theme.primary : Theme.inactive
                                            font {
                                                family: Theme.font
                                                pixelSize: 10
                                                bold: isCurrent
                                            }
                                            anchors.verticalCenter: parent.verticalCenter
                                        }
                                    }

                                    MouseArea {
                                        id: tabMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Services.Audio.setTab(modelData.id)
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
            }
        }
    }
}
