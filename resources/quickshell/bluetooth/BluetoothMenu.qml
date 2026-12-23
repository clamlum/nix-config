pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"
import "../components"
import "../services" as Services

FocusScope {
    id: root

    readonly property var filteredDevices: {
        const list = Services.Bluetooth.devices
        const q = filterBar.text.trim().toLowerCase()
        if (!q)
            return list
        return list.filter(d => {
            if (!d)
                return false
            const name = Services.Bluetooth.displayName(d).toLowerCase()
            const addr = (d.address || "").toLowerCase()
            const type = Services.Bluetooth.deviceTypeLabel(d).toLowerCase()
            return name.includes(q) || addr.includes(q) || type.includes(q)
        })
    }

    Keys.onEscapePressed: {
        if (filterBar.text.length > 0) {
            filterBar.clear()
            root.forceActiveFocus()
        } else {
            Services.Bluetooth.closeMenu()
        }
    }

    MenuPanel {
        id: panel
        title: "Bluetooth"
        panelWidth: Config.bluetoothMenuWidth
        desiredHeight: 24
            + panel.headerImplicitHeight
            + 10 + 1
            + (sectionHeader.visible ? 10 + sectionHeader.implicitHeight : 0)
            + (filterBar.visible ? 10 + filterBar.implicitHeight : 0)
            + 10 + deviceListDesiredHeight

        readonly property int deviceListDesiredHeight: {
            if (!Services.Bluetooth.available)
                return 112
            if (Services.Bluetooth.blocked || !Services.Bluetooth.enabled || root.filteredDevices.length === 0)
                return 116
            return Math.max(66, Math.min(360, deviceList.contentHeight))
        }

        onCloseRequested: Services.Bluetooth.closeMenu()

        headerPrefixData: [
            StatusBadge {
                visible: Services.Bluetooth.blocked
                text: "Blocked"
                textColor: Theme.critical
                borderColor: Theme.critical
                fillColor: Theme.surface
                badgeHeight: 20
                horizontalPadding: 10
            }
        ]

        headerActionsData: [
            ActionButton {
                visible: Services.Bluetooth.available && Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                icon: "󰑐"
                text: Services.Bluetooth.discovering ? "Scanning" : "Scan"
                active: Services.Bluetooth.discovering
                onClicked: Services.Bluetooth.toggleScan()
            },
            ActionButton {
                visible: Services.Bluetooth.available
                icon: Services.Bluetooth.enabled && !Services.Bluetooth.blocked ? "" : "󰂲"
                text: Services.Bluetooth.blocked ? "HW Off" : (Services.Bluetooth.enabled ? "On" : "Off")
                active: Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                enabled: !Services.Bluetooth.blocked
                onClicked: Services.Bluetooth.togglePower()
            }
        ]

        // Devices section header
        RowLayout {
            id: sectionHeader
            Layout.fillWidth: true
            visible: Services.Bluetooth.available
            spacing: 8

            Text {
                text: "Devices"
                color: Theme.textSecondary
                font {
                    family: Theme.font
                    pixelSize: 12
                    bold: true
                }
            }

            StatusBadge {
                visible: Services.Bluetooth.enabled && Services.Bluetooth.devices.length > 0
                text: String(root.filteredDevices.length)
                fillColor: Theme.surface
                badgeHeight: 18
                horizontalPadding: 10
            }

            Item { Layout.fillWidth: true }

            ActionButton {
                visible: Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                text: Services.Bluetooth.discoverable ? "Visible" : "Hidden"
                active: Services.Bluetooth.discoverable
                buttonHeight: 22
                fontSize: 10
                onClicked: Services.Bluetooth.toggleDiscoverable()
            }
        }

        SearchField {
            id: filterBar
            Layout.fillWidth: true
            placeholder: "Filter devices..."
            visible: Services.Bluetooth.available
                && Services.Bluetooth.enabled
                && !Services.Bluetooth.blocked
                && Services.Bluetooth.devices.length > 0
            onEscapePressed: Services.Bluetooth.closeMenu()
        }

        // Device list / empty / disabled states
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: deviceList
                anchors.fill: parent
                spacing: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.filteredDevices
                visible: Services.Bluetooth.available
                    && Services.Bluetooth.enabled
                    && !Services.Bluetooth.blocked
                    && root.filteredDevices.length > 0

                delegate: BluetoothItem {
                    required property var modelData
                    device: modelData
                    cardWidth: deviceList.width
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 8
                visible: !Services.Bluetooth.available
                    || Services.Bluetooth.blocked
                    || !Services.Bluetooth.enabled
                    || root.filteredDevices.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (!Services.Bluetooth.available || Services.Bluetooth.blocked || !Services.Bluetooth.enabled)
                        ? "󰂲"
                        : ""
                    color: Theme.inactive
                    font {
                        family: Theme.font
                        pixelSize: 28
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: {
                        if (!Services.Bluetooth.available)
                            return "No Bluetooth adapter found"
                        if (Services.Bluetooth.blocked)
                            return "Bluetooth disabled by hardware switch"
                        if (!Services.Bluetooth.enabled)
                            return "Bluetooth is turned off"
                        if (filterBar.text.trim() !== "")
                            return "No matching devices"
                        if (Services.Bluetooth.discovering)
                            return "Scanning for devices..."
                        return "No devices found"
                    }
                    color: Theme.textSecondary
                    font {
                        family: Theme.font
                        pixelSize: 12
                    }
                }

                ActionButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: Services.Bluetooth.available
                        && !Services.Bluetooth.blocked
                        && (!Services.Bluetooth.enabled || (filterBar.text.trim() === "" && !Services.Bluetooth.discovering))
                    text: !Services.Bluetooth.enabled ? "Enable Bluetooth" : "Scan for Devices"
                    primary: true
                    buttonHeight: 26
                    horizontalPadding: 18
                    onClicked: {
                        if (!Services.Bluetooth.enabled)
                            Services.Bluetooth.togglePower()
                        else
                            Services.Bluetooth.startScan()
                    }
                }
            }
        }
    }
}
