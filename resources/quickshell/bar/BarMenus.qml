import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"
import "../audio"
import "../bluetooth"
import "../network"
import "../notifications"
import "../services" as Services

Scope {
    id: root

    function closeAllMenus() {
        Services.Notifications.closeCenter()
        Services.Network.closeMenu()
        Services.Bluetooth.closeMenu()
        Services.Audio.closeMenu()
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: menuWindow
            required property var modelData

            readonly property bool audioOpen: Services.Audio.menuOpen && Services.Audio.isMenuScreen(modelData.name)
            readonly property bool bluetoothOpen: Services.Bluetooth.menuOpen && Services.Bluetooth.isMenuScreen(modelData.name)
            readonly property bool networkOpen: Services.Network.menuOpen && Services.Network.isMenuScreen(modelData.name)
            readonly property bool notificationsOpen: Services.Notifications.centerOpen && Services.Notifications.isCenterScreen(modelData.name)

            readonly property bool anyOpen: audioOpen || bluetoothOpen || networkOpen || notificationsOpen

            screen: modelData
            visible: anyOpen

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.top: Config.barPosition === "top" ? Theme.barHeight : 0
            margins.bottom: Config.barPosition === "bottom" ? Theme.barHeight : 0

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:bar-menu"
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            onVisibleChanged: {
                if (visible) {
                    if (audioOpen)
                        audioMenu.forceActiveFocus()
                    else if (bluetoothOpen)
                        bluetoothMenu.forceActiveFocus()
                    else if (networkOpen)
                        networkMenu.forceActiveFocus()
                    else if (notificationsOpen)
                        notificationCenter.forceActiveFocus()
                }
            }

            // Transparent click-outside backdrop
            MouseArea {
                anchors.fill: parent
                onClicked: root.closeAllMenus()
            }

            AudioMenu {
                id: audioMenu
                anchors.fill: parent
                visible: menuWindow.audioOpen
            }

            BluetoothMenu {
                id: bluetoothMenu
                anchors.fill: parent
                visible: menuWindow.bluetoothOpen
            }

            NetworkMenu {
                id: networkMenu
                anchors.fill: parent
                visible: menuWindow.networkOpen
            }

            NotificationCenter {
                id: notificationCenter
                anchors.fill: parent
                visible: menuWindow.notificationsOpen
            }
        }
    }
}
