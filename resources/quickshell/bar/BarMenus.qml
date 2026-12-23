pragma ComponentBehavior: Bound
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

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: menuWindow
            required property var modelData

            readonly property bool audioOpen: Services.Audio.isMenuScreen(modelData.name)
            readonly property bool bluetoothOpen: Services.Bluetooth.isMenuScreen(modelData.name)
            readonly property bool networkOpen: Services.Network.isMenuScreen(modelData.name)
            readonly property bool notificationsOpen: Services.Notifications.isCenterScreen(modelData.name)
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

            // Transparent click-outside backdrop
            MouseArea {
                anchors.fill: parent
                onClicked: Services.ShellUtils.closeAllMenus()
            }

            Loader {
                anchors.fill: parent
                active: menuWindow.audioOpen
                sourceComponent: AudioMenu {}
                onLoaded: if (item) item.forceActiveFocus()
            }

            Loader {
                anchors.fill: parent
                active: menuWindow.bluetoothOpen
                sourceComponent: BluetoothMenu {}
                onLoaded: if (item) item.forceActiveFocus()
            }

            Loader {
                anchors.fill: parent
                active: menuWindow.networkOpen
                sourceComponent: NetworkMenu {}
                onLoaded: if (item) item.forceActiveFocus()
            }

            Loader {
                anchors.fill: parent
                active: menuWindow.notificationsOpen
                sourceComponent: NotificationCenter {}
                onLoaded: if (item) item.forceActiveFocus()
            }
        }
    }
}
