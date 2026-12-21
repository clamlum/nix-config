import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth as Bluez
import "../"
import "../services" as Services

Rectangle {
    id: root

    required property var device
    property int cardWidth: 328

    readonly property bool isConnected: device?.connected ?? false
    readonly property bool isConnecting: device ? device.state === Bluez.BluetoothDeviceState.Connecting : false
    readonly property bool isDisconnecting: device ? device.state === Bluez.BluetoothDeviceState.Disconnecting : false
    readonly property bool isPairing: device?.pairing ?? false
    readonly property bool isPaired: (device?.paired ?? false) || (device?.bonded ?? false)
    readonly property bool isTrusted: device?.trusted ?? false
    readonly property bool isBusy: isConnecting || isDisconnecting
    readonly property bool hasBattery: device?.batteryAvailable ?? false
    readonly property int batteryLevel: hasBattery ? Math.round((device.battery || 0) * 100) : 0
    readonly property string devName: Services.Bluetooth.displayName(device)
    readonly property string devAddress: device?.address ?? ""
    readonly property string devType: Services.Bluetooth.deviceTypeLabel(device)
    readonly property bool addrCopied: devAddress !== "" && Services.Bluetooth.copiedValue === devAddress

    readonly property string statusBadgeText: {
        if (isConnected)
            return "Connected"
        if (isPairing)
            return "Pairing"
        if (isConnecting)
            return "Connecting"
        if (isDisconnecting)
            return "Disconnecting"
        if (isPaired)
            return "Paired"
        return ""
    }

    readonly property color statusBadgeColor: {
        if (isConnected)
            return Theme.primary
        if (isConnecting || isPairing)
            return Theme.secondary
        return Theme.textSecondary
    }

    readonly property color statusBadgeBorder: {
        if (isConnected)
            return Theme.primary
        if (isConnecting || isPairing)
            return Theme.secondary
        return Theme.muted
    }

    width: cardWidth
    implicitWidth: cardWidth
    implicitHeight: mainRow.implicitHeight + 16

    radius: 0
    color: rowHover.hovered ? Theme.surfaceHover : Theme.surface
    border.width: 1
    border.color: {
        if (isConnected)
            return Theme.primary
        if (isConnecting || isPairing || rowHover.hovered)
            return Theme.secondary
        return Theme.muted
    }
    clip: true

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Behavior on border.color {
        ColorAnimation { duration: 120 }
    }

    HoverHandler {
        id: rowHover
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.isBusy
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (root.device)
                Services.Bluetooth.activateDevice(root.device)
        }
    }

    RowLayout {
        id: mainRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 10

        // Device icon
        Text {
            Layout.preferredWidth: 24
            Layout.alignment: Qt.AlignVCenter
            text: Services.Bluetooth.deviceIcon(root.device)
            color: root.isConnected
                ? Theme.primary
                : ((root.isConnecting || root.isPairing) ? Theme.secondary : Theme.text)
            font {
                family: Theme.font
                pixelSize: 20
            }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        // Device name & metadata
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    Layout.preferredWidth: Math.ceil(implicitWidth) + 2
                    Layout.maximumWidth: Math.ceil(implicitWidth) + 2
                    text: root.devName
                    color: Theme.text
                    elide: Text.ElideRight
                    font {
                        family: Theme.font
                        pixelSize: 13
                        bold: root.isConnected || root.isConnecting || root.isPairing
                    }
                }

                Rectangle {
                    visible: root.statusBadgeText !== ""
                    implicitWidth: badgeText.implicitWidth + 8
                    implicitHeight: 16
                    radius: 0
                    color: Theme.background
                    border.width: 1
                    border.color: root.statusBadgeBorder

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: root.statusBadgeText
                        color: root.statusBadgeColor
                        font {
                            family: Theme.font
                            pixelSize: 10
                            bold: true
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 0
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // Battery readout (when available)
                Text {
                    visible: root.hasBattery
                    text: `󰁹 ${root.batteryLevel}%`
                    color: root.batteryLevel <= 20
                        ? Theme.critical
                        : (root.isConnected ? Theme.primary : Theme.textSecondary)
                    font {
                        family: Theme.font
                        pixelSize: 11
                        bold: root.batteryLevel <= 20
                    }
                }

                // Device type
                Text {
                    visible: root.devType !== ""
                    text: root.hasBattery ? `· ${root.devType}` : root.devType
                    color: Theme.textSecondary
                    font {
                        family: Theme.font
                        pixelSize: 11
                    }
                }

                // MAC address (click to copy)
                Text {
                    visible: root.devAddress !== "" && (!root.hasBattery || root.devType === "")
                    Layout.fillWidth: true
                    Layout.preferredWidth: Math.ceil(implicitWidth) + 2
                    Layout.maximumWidth: Math.ceil(implicitWidth) + 2
                    text: {
                        const prefix = (root.hasBattery || root.devType !== "") ? "· " : ""
                        return root.addrCopied ? `${prefix}Copied` : `${prefix}${root.devAddress}`
                    }
                    color: root.addrCopied
                        ? Theme.primary
                        : (addrMouse.containsMouse ? Theme.text : Theme.textSecondary)
                    elide: Text.ElideRight
                    font {
                        family: Theme.font
                        pixelSize: 11
                    }

                    MouseArea {
                        id: addrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Services.Bluetooth.copyText(root.devAddress)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 0
                }
            }
        }

        // Trust toggle button (for paired devices)
        Rectangle {
            visible: root.isPaired && !root.isBusy && !root.isPairing
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter
            radius: 0
            color: trustMouse.containsMouse ? Theme.muted : Theme.background
            border.width: 1
            border.color: root.isTrusted
                ? Theme.primary
                : (trustMouse.containsMouse ? Theme.secondary : Theme.muted)

            Behavior on color { ColorAnimation { duration: 100 } }
            Behavior on border.color { ColorAnimation { duration: 100 } }

            Text {
                anchors.centerIn: parent
                text: "󰦝"
                color: root.isTrusted
                    ? Theme.primary
                    : (trustMouse.containsMouse ? Theme.text : Theme.textSecondary)
                font {
                    family: Theme.font
                    pixelSize: 14
                }
            }

            MouseArea {
                id: trustMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.device)
                        Services.Bluetooth.toggleTrust(root.device)
                }
            }
        }

        // Forget button (for paired devices)
        Rectangle {
            visible: root.isPaired && !root.isBusy && !root.isPairing
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter
            radius: 0
            color: forgetMouse.containsMouse ? Theme.muted : Theme.background
            border.width: 1
            border.color: forgetMouse.containsMouse ? Theme.critical : Theme.muted

            Behavior on color { ColorAnimation { duration: 100 } }
            Behavior on border.color { ColorAnimation { duration: 100 } }

            Text {
                anchors.centerIn: parent
                text: "󰆴"
                color: forgetMouse.containsMouse ? Theme.critical : Theme.textSecondary
                font {
                    family: Theme.font
                    pixelSize: 14
                }
            }

            MouseArea {
                id: forgetMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.device)
                        Services.Bluetooth.forgetDevice(root.device)
                }
            }
        }
    }
}
