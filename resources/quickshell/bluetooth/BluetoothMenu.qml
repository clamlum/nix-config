import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../services" as Services

Scope {
    id: root

    property string filterQuery: ""

    readonly property var filteredDevices: {
        const list = Services.Bluetooth.devices
        const q = filterQuery.trim().toLowerCase()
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

    Connections {
        target: Services.Bluetooth
        function onMenuOpenChanged() {
            if (!Services.Bluetooth.menuOpen) {
                root.filterQuery = ""
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: menuWindow
            required property var modelData

            readonly property bool targeted: Services.Bluetooth.isMenuScreen(modelData.name)
            readonly property bool barAtBottom: Config.barPosition === "bottom"
            readonly property int topGap: 12
            readonly property int bottomGap: 12
            readonly property int maxPanelHeight: Math.max(240, Math.min(640, height - topGap - bottomGap))

            screen: modelData
            visible: targeted && Services.Bluetooth.menuOpen

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.top: Config.barPosition === "top" ? Theme.barHeight : 0
            margins.bottom: Config.barPosition === "bottom" ? Theme.barHeight : 0

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:bluetooth-menu"
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            onVisibleChanged: {
                if (visible) {
                    filterInput.text = ""
                    keyScope.forceActiveFocus()
                }
            }

            FocusScope {
                id: keyScope
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: {
                    if (filterInput.text.length > 0) {
                        filterInput.text = ""
                        keyScope.forceActiveFocus()
                    } else {
                        Services.Bluetooth.closeMenu()
                    }
                }

                // Transparent click-outside backdrop
                MouseArea {
                    anchors.fill: parent
                    onClicked: Services.Bluetooth.closeMenu()
                }

                // Bluetooth menu panel
                Rectangle {
                    id: panel

                    readonly property int deviceListDesiredHeight: {
                        if (!Services.Bluetooth.available)
                            return 112
                        if (Services.Bluetooth.blocked || !Services.Bluetooth.enabled || root.filteredDevices.length === 0)
                            return 116
                        return Math.max(66, Math.min(360, deviceList.contentHeight))
                    }

                    readonly property int desiredHeight:
                        24
                        + headerRow.implicitHeight
                        + 10 + 1
                        + (sectionHeader.visible ? 10 + sectionHeader.implicitHeight : 0)
                        + (filterBar.visible ? 10 + filterBar.implicitHeight : 0)
                        + 10 + deviceListDesiredHeight

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.bottom: menuWindow.barAtBottom ? parent.bottom : undefined
                    anchors.bottomMargin: menuWindow.bottomGap
                    anchors.top: menuWindow.barAtBottom ? undefined : parent.top
                    anchors.topMargin: menuWindow.topGap

                    width: Config.bluetoothMenuWidth
                    height: Math.min(menuWindow.maxPanelHeight, Math.max(160, desiredHeight))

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
                                text: "Bluetooth"
                                color: Theme.text
                                font {
                                    family: Theme.font
                                    pixelSize: 14
                                    bold: true
                                }
                            }

                            Rectangle {
                                visible: Services.Bluetooth.blocked
                                implicitWidth: blockedText.implicitWidth + 10
                                implicitHeight: 20
                                radius: 0
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.critical

                                Text {
                                    id: blockedText
                                    anchors.centerIn: parent
                                    text: "Blocked"
                                    color: Theme.critical
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                        bold: true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Scan toggle button
                            Rectangle {
                                visible: Services.Bluetooth.available && Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                                implicitWidth: scanRow.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                color: Services.Bluetooth.discovering
                                    ? Theme.secondary
                                    : (scanMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: Services.Bluetooth.discovering
                                    ? Theme.secondary
                                    : (scanMouse.containsMouse ? Theme.primary : Theme.muted)

                                Row {
                                    id: scanRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: "󰑐"
                                        color: Services.Bluetooth.discovering ? Theme.background : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 14
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: Services.Bluetooth.discovering ? "Scanning" : "Scan"
                                        color: Services.Bluetooth.discovering ? Theme.background : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                            bold: true
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: scanMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Bluetooth.toggleScan()
                                }
                            }

                            // Power toggle button
                            Rectangle {
                                visible: Services.Bluetooth.available
                                readonly property bool canToggle: !Services.Bluetooth.blocked
                                readonly property bool isOn: canToggle && Services.Bluetooth.enabled

                                implicitWidth: powerRow.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                opacity: canToggle ? 1.0 : 0.45
                                color: isOn
                                    ? Theme.secondary
                                    : (powerMouse.containsMouse && canToggle ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: isOn ? Theme.secondary : Theme.muted

                                Row {
                                    id: powerRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: Services.Bluetooth.enabled && !Services.Bluetooth.blocked ? "" : "󰂲"
                                        color: Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                                            ? Theme.background
                                            : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 14
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: Services.Bluetooth.blocked
                                            ? "HW Off"
                                            : (Services.Bluetooth.enabled ? "On" : "Off")
                                        color: Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                                            ? Theme.background
                                            : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                            bold: true
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: powerMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !Services.Bluetooth.blocked
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Services.Bluetooth.togglePower()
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
                                    onClicked: Services.Bluetooth.closeMenu()
                                }
                            }
                        }

                        // Divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.muted
                        }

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

                            Rectangle {
                                visible: Services.Bluetooth.enabled && Services.Bluetooth.devices.length > 0
                                implicitWidth: devCountText.implicitWidth + 10
                                implicitHeight: 18
                                radius: 0
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.muted

                                Text {
                                    id: devCountText
                                    anchors.centerIn: parent
                                    text: String(root.filteredDevices.length)
                                    color: Theme.primary
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                        bold: true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Discoverable toggle button
                            Rectangle {
                                visible: Services.Bluetooth.enabled && !Services.Bluetooth.blocked
                                implicitWidth: visibleToggleText.implicitWidth + 12
                                implicitHeight: 22
                                radius: 0
                                color: Services.Bluetooth.discoverable
                                    ? Theme.secondary
                                    : (visibleToggleMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: Services.Bluetooth.discoverable
                                    ? Theme.secondary
                                    : (visibleToggleMouse.containsMouse ? Theme.primary : Theme.muted)

                                Text {
                                    id: visibleToggleText
                                    anchors.centerIn: parent
                                    text: Services.Bluetooth.discoverable ? "Visible" : "Hidden"
                                    color: Services.Bluetooth.discoverable ? Theme.background : Theme.text
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                        bold: true
                                    }
                                }

                                MouseArea {
                                    id: visibleToggleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Bluetooth.toggleDiscoverable()
                                }
                            }
                        }

                        // Filter bar
                        Rectangle {
                            id: filterBar
                            Layout.fillWidth: true
                            implicitHeight: 28
                            Layout.preferredHeight: 28
                            visible: Services.Bluetooth.available
                                && Services.Bluetooth.enabled
                                && !Services.Bluetooth.blocked
                                && Services.Bluetooth.devices.length > 0
                            radius: 0
                            color: Theme.surface
                            border.width: 1
                            border.color: filterInput.activeFocus ? Theme.secondary : Theme.muted

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 6

                                Text {
                                    text: ""
                                    color: Theme.textSecondary
                                    font {
                                        family: Theme.font
                                        pixelSize: 11
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: filterInput.text.length === 0
                                        text: "Filter devices..."
                                        color: Theme.inactive
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                        }
                                    }

                                    TextInput {
                                        id: filterInput
                                        anchors.fill: parent
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: Theme.text
                                        selectionColor: Theme.secondary
                                        selectedTextColor: Theme.background
                                        clip: true
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                        }
                                        onTextChanged: root.filterQuery = text
                                        Keys.onEscapePressed: event => {
                                            if (text.length > 0) {
                                                text = ""
                                            } else {
                                                Services.Bluetooth.closeMenu()
                                            }
                                            event.accepted = true
                                        }
                                    }
                                }

                                Item {
                                    visible: filterInput.text.length > 0
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: clearFilterMouse.containsMouse ? Theme.text : Theme.textSecondary
                                        font {
                                            family: Theme.font
                                            pixelSize: 14
                                            bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: clearFilterMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: filterInput.text = ""
                                    }
                                }
                            }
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
                                        if (root.filterQuery.trim() !== "")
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

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: Services.Bluetooth.available
                                        && !Services.Bluetooth.blocked
                                        && (!Services.Bluetooth.enabled || (root.filterQuery.trim() === "" && !Services.Bluetooth.discovering))
                                    implicitWidth: emptyActionLabel.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 0
                                    color: emptyActionMouse.containsMouse ? Theme.secondary : Theme.primary
                                    border.width: 1
                                    border.color: Theme.primary

                                    Text {
                                        id: emptyActionLabel
                                        anchors.centerIn: parent
                                        text: !Services.Bluetooth.enabled ? "Enable Bluetooth" : "Scan for Devices"
                                        color: Theme.background
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                            bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: emptyActionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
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
                }
            }
        }
    }
}
