pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"
import "../components"
import "../services" as Services

FocusScope {
    id: root

    Keys.onEscapePressed: {
        Services.Notifications.closeCenter()
    }

    MenuPanel {
        title: "Notifications"
        panelWidth: Config.notificationWidth + 32
        fullHeight: true

        onCloseRequested: Services.Notifications.closeCenter()

        headerPrefixData: [
            StatusBadge {
                visible: Services.Notifications.count > 0
                text: String(Services.Notifications.count)
                fillColor: Theme.surface
                badgeHeight: 20
                fontSize: 11
                horizontalPadding: 10
            }
        ]

        headerActionsData: [
            ActionButton {
                icon: Services.Notifications.dnd ? "󰂛" : "󰂚"
                iconSize: 13
                iconScale: Services.Notifications.dnd ? 1.21 : 1.0
                text: "DND"
                active: Services.Notifications.dnd
                onClicked: Services.Notifications.toggleDnd()
            },
            ActionButton {
                text: "Clear"
                enabled: Services.Notifications.count > 0
                onClicked: Services.Notifications.clearAll()
            }
        ]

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
                    scale: Services.Notifications.dnd ? 1.21 : 1.0
                    transformOrigin: Item.Center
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
