import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../services" as Services

Scope {
    id: root

    readonly property int drawerWidth: Config.notificationWidth + 32

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: centerWindow
            required property var modelData

            readonly property bool targeted: Services.Notifications.isCenterScreen(modelData.name)
            readonly property int topGap: 12
            readonly property int bottomGap: 12

            screen: modelData
            visible: targeted && Services.Notifications.centerOpen

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.top: Config.barPosition === "top" ? Theme.barHeight : 0
            margins.bottom: Config.barPosition === "bottom" ? Theme.barHeight : 0

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:notification-center"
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

                Keys.onEscapePressed: {
                    Services.Notifications.closeCenter()
                }

                // Transparent click-outside backdrop
                MouseArea {
                    anchors.fill: parent
                    onClicked: Services.Notifications.closeCenter()
                }

                // Notification center drawer
                Rectangle {
                    id: drawer
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.top: parent.top
                    anchors.topMargin: centerWindow.topGap
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: centerWindow.bottomGap
                    width: root.drawerWidth

                    radius: 0
                    color: Theme.background
                    border.width: 2
                    border.color: Theme.secondary

                    // Swallow clicks inside the drawer so backdrop does not close it
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Header bar
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Notifications"
                                color: Theme.text
                                font {
                                    family: Theme.font
                                    pixelSize: 14
                                    bold: true
                                }
                            }

                            Rectangle {
                                visible: Services.Notifications.count > 0
                                implicitWidth: countText.implicitWidth + 10
                                implicitHeight: 20
                                radius: 0
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.muted

                                Text {
                                    id: countText
                                    anchors.centerIn: parent
                                    text: String(Services.Notifications.count)
                                    color: Theme.primary
                                    font {
                                        family: Theme.font
                                        pixelSize: 11
                                        bold: true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // DND toggle button
                            Rectangle {
                                implicitWidth: dndRow.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                color: Services.Notifications.dnd
                                    ? Theme.secondary
                                    : (dndMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: Services.Notifications.dnd ? Theme.secondary : Theme.muted

                                Row {
                                    id: dndRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: Services.Notifications.dnd ? "󰂛" : "󰂚"
                                        color: Services.Notifications.dnd ? Theme.background : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 13
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: "DND"
                                        color: Services.Notifications.dnd ? Theme.background : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                            bold: true
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: dndMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Notifications.toggleDnd()
                                }
                            }

                            // Clear all button
                            Rectangle {
                                implicitWidth: clearLabel.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                opacity: Services.Notifications.count > 0 ? 1.0 : 0.45
                                color: clearMouse.containsMouse && Services.Notifications.count > 0
                                    ? Theme.surfaceHover
                                    : Theme.surface
                                border.width: 1
                                border.color: clearMouse.containsMouse && Services.Notifications.count > 0
                                    ? Theme.primary
                                    : Theme.muted

                                Text {
                                    id: clearLabel
                                    anchors.centerIn: parent
                                    text: "Clear"
                                    color: Theme.text
                                    font {
                                        family: Theme.font
                                        pixelSize: 11
                                        bold: true
                                    }
                                }

                                MouseArea {
                                    id: clearMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: Services.Notifications.count > 0
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Services.Notifications.clearAll()
                                }
                            }

                            // Close button
                            Item {
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 24

                                Text {
                                    anchors.centerIn: parent
                                    text: "×"
                                    color: closeCenterMouse.containsMouse ? Theme.text : Theme.textSecondary
                                    font {
                                        family: Theme.font
                                        pixelSize: 16
                                        bold: true
                                    }
                                }

                                MouseArea {
                                    id: closeCenterMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Notifications.closeCenter()
                                }
                            }
                        }

                        // Divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.muted
                        }

                        // Notification list or empty state
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ListView {
                                id: historyList
                                anchors.fill: parent
                                spacing: 8
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: Services.Notifications.entries
                                visible: Services.Notifications.count > 0

                                delegate: NotificationCard {
                                    required property var modelData
                                    entry: modelData
                                    isPopup: false
                                    cardWidth: historyList.width
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 8
                                visible: Services.Notifications.count === 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Services.Notifications.dnd ? "󰂛" : "󰂚"
                                    color: Theme.inactive
                                    font {
                                        family: Theme.font
                                        pixelSize: 32
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Services.Notifications.dnd ? "Do Not Disturb" : "No notifications"
                                    color: Theme.textSecondary
                                    font {
                                        family: Theme.font
                                        pixelSize: 13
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
