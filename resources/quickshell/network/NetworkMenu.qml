pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"
import "../components"
import "../services" as Services

FocusScope {
    id: root

    readonly property var filteredWifiNetworks: {
        const list = Services.Network.wifiNetworks
        const q = filterBar.text.trim().toLowerCase()
        if (!q)
            return list
        return list.filter(n => n && (n.name || "").toLowerCase().includes(q))
    }

    function submitHiddenNetwork() {
        if (hiddenSsidInput.text.trim() === "" || Services.Network.hiddenConnecting)
            return
        const s = hiddenSsidInput.text
        const p = hiddenPassField.text
        hiddenPassField.clear()
        Services.Network.connectHiddenNetwork(s, p)
    }

    Connections {
        target: Services.Network
        function onHiddenFormOpenChanged() {
            if (!Services.Network.hiddenFormOpen) {
                hiddenPassField.showPassword = false
            } else {
                hiddenSsidInput.text = ""
                hiddenPassField.clear()
                Qt.callLater(() => hiddenSsidInput.forceActiveFocus())
            }
        }
    }

    Keys.onEscapePressed: {
        if (Services.Network.promptingSsid !== "") {
            Services.Network.cancelPasswordPrompt()
            root.forceActiveFocus()
        } else if (Services.Network.hiddenFormOpen) {
            Services.Network.hiddenFormOpen = false
            root.forceActiveFocus()
        } else if (filterBar.text.length > 0) {
            filterBar.clear()
            root.forceActiveFocus()
        } else {
            Services.Network.closeMenu()
        }
    }

    MenuPanel {
        id: panel
        title: "Network"
        panelWidth: Config.networkMenuWidth

        readonly property int wifiListDesiredHeight: {
            if (!Services.Network.wifiAvailable)
                return 0
            if (!Services.Network.wifiHardwareEnabled || !Services.Network.wifiEnabled || root.filteredWifiNetworks.length === 0)
                return 112
            return Math.max(66, Math.min(340, wifiList.contentHeight))
        }

        readonly property int noDevicesHeight: (!Services.Network.ethernetAvailable && !Services.Network.wifiAvailable) ? 112 : 0

        desiredHeight: 24
            + panel.headerImplicitHeight
            + 10 + 1
            + (globalErrorBanner.visible ? 10 + globalErrorBanner.implicitHeight : 0)
            + (wiredSection.visible ? 10 + wiredSection.implicitHeight : 0)
            + (vpnSection.visible ? 10 + vpnSection.implicitHeight : 0)
            + (wifiSectionHeader.visible ? 10 + wifiSectionHeader.implicitHeight : 0)
            + (hiddenFormCard.visible ? 10 + hiddenFormCard.implicitHeight : 0)
            + (filterBar.visible ? 10 + filterBar.implicitHeight : 0)
            + (Services.Network.wifiAvailable ? 10 + wifiListDesiredHeight : 0)
            + (noDevicesHeight > 0 ? 10 + noDevicesHeight : 0)

        onCloseRequested: Services.Network.closeMenu()

        headerPrefixData: [
            StatusBadge {
                visible: Services.Network.connectivityBadge !== ""
                text: Services.Network.connectivityBadge
                textColor: Theme.critical
                borderColor: Theme.critical
                fillColor: Theme.surface
                badgeHeight: 20
                horizontalPadding: 10
            }
        ]

        headerActionsData: [
            ActionButton {
                visible: Services.Network.wifiAvailable && Services.Network.wifiEnabled && Services.Network.wifiHardwareEnabled
                icon: "󰑐"
                text: Services.Network.rescanning ? "Scanning" : "Scan"
                enabled: !Services.Network.rescanning
                onClicked: Services.Network.rescanWifi()
            },
            ActionButton {
                visible: Services.Network.wifiAvailable
                icon: !Services.Network.wifiHardwareEnabled
                    ? "󰤮"
                    : (Services.Network.wifiEnabled ? "󰤨" : "󰤭")
                iconSize: 15
                text: Services.Network.wifiHardwareEnabled ? "Wi-Fi" : "HW Off"
                active: Services.Network.wifiHardwareEnabled && Services.Network.wifiEnabled
                enabled: Services.Network.wifiHardwareEnabled
                onClicked: Services.Network.toggleWifi()
            }
        ]

        // Global error banner
        Rectangle {
            id: globalErrorBanner
            Layout.fillWidth: true
            visible: Services.Network.errorMessage !== "" && Services.Network.errorSsid === ""
            implicitHeight: globalErrRow.implicitHeight + 12
            radius: 0
            color: Theme.surface
            border.width: 1
            border.color: Theme.critical

            RowLayout {
                id: globalErrRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 8
                anchors.rightMargin: 6
                spacing: 6

                Text {
                    text: "󰀦"
                    color: Theme.critical
                    font {
                        family: Theme.font
                        pixelSize: 14
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: Services.Network.errorMessage
                    color: Theme.critical
                    wrapMode: Text.Wrap
                    font {
                        family: Theme.font
                        pixelSize: 11
                    }
                }

                IconButton {
                    icon: "×"
                    frameless: true
                    bold: true
                    buttonWidth: 18
                    buttonHeight: 18
                    iconSize: 14
                    onClicked: Services.Network.clearError()
                }
            }
        }

        // Wired / Ethernet section
        ColumnLayout {
            id: wiredSection
            Layout.fillWidth: true
            visible: Services.Network.wiredDevices.length > 0
            spacing: 6

            Repeater {
                model: Services.Network.wiredDevices

                delegate: Rectangle {
                    id: wiredCard
                    required property var modelData

                    readonly property bool devConnected: modelData?.connected ?? false
                    readonly property bool devHasLink: modelData?.hasLink ?? false
                    readonly property int devSpeed: modelData?.linkSpeed ?? 0
                    readonly property string devName: modelData?.name ?? ""
                    readonly property string devIp: Services.Network.ipForDevice(devName)
                    readonly property string devConnName: Services.Network.connectionNameForDevice(devName)
                        || modelData?.network?.name
                        || "Ethernet"
                    readonly property bool ipCopied: devIp !== "" && Services.ShellUtils.copiedValue === devIp

                    Layout.fillWidth: true
                    implicitHeight: wiredRow.implicitHeight + 16
                    radius: 0
                    color: wiredHover.hovered ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: devConnected ? Theme.primary : Theme.muted

                    Behavior on color { ColorAnimation { duration: 120 } }
                    HoverHandler { id: wiredHover }

                    MouseArea {
                        anchors.fill: parent
                        enabled: wiredCard.devConnected || wiredCard.devHasLink
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (wiredCard.devConnected)
                                Services.Network.disconnectWired(wiredCard.modelData)
                            else
                                Services.Network.connectWired(wiredCard.modelData)
                        }
                    }

                    RowLayout {
                        id: wiredRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        Text {
                            Layout.preferredWidth: 24
                            Layout.alignment: Qt.AlignVCenter
                            text: ""
                            color: wiredCard.devConnected
                                ? Theme.primary
                                : (wiredCard.devHasLink ? Theme.text : Theme.inactive)
                            font {
                                family: Theme.font
                                pixelSize: 18
                            }
                            horizontalAlignment: Text.AlignHCenter
                        }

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
                                    text: wiredCard.devConnected ? wiredCard.devConnName : "Ethernet"
                                    color: Theme.text
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.font
                                        pixelSize: 13
                                        bold: wiredCard.devConnected
                                    }
                                }

                                StatusBadge {
                                    visible: wiredCard.devName !== ""
                                    text: wiredCard.devName
                                    bold: false
                                    textColor: wiredCard.devConnected ? Theme.primary : Theme.textSecondary
                                    borderColor: wiredCard.devConnected ? Theme.primary : Theme.muted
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

                                Text {
                                    text: {
                                        if (wiredCard.devConnected) {
                                            return wiredCard.devSpeed > 0
                                                ? `${wiredCard.devSpeed} Mbps`
                                                : "Connected"
                                        }
                                        return wiredCard.devHasLink ? "Disconnected" : "Cable unplugged"
                                    }
                                    color: wiredCard.devConnected ? Theme.textSecondary : Theme.inactive
                                    font {
                                        family: Theme.font
                                        pixelSize: 11
                                    }
                                }

                                Text {
                                    visible: wiredCard.devConnected && wiredCard.devIp !== ""
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: Math.ceil(implicitWidth) + 2
                                    Layout.maximumWidth: Math.ceil(implicitWidth) + 2
                                    text: wiredCard.ipCopied ? "· Copied" : `· ${wiredCard.devIp}`
                                    color: wiredCard.ipCopied
                                        ? Theme.primary
                                        : (wiredIpMouse.containsMouse ? Theme.text : Theme.textSecondary)
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.font
                                        pixelSize: 11
                                    }

                                    MouseArea {
                                        id: wiredIpMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Services.ShellUtils.copyText(wiredCard.devIp)
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.preferredWidth: 0
                                }
                            }
                        }
                    }
                }
            }
        }

        // VPN section (WireGuard wg0 + NM VPN profiles)
        component VpnCard: Rectangle {
            id: vpnRoot
            property string vpnTitle: ""
            property string inactiveLabel: "VPN"
            property bool isActive: false
            property bool isBusy: false
            signal toggled()

            Layout.fillWidth: true
            implicitHeight: vpnRow.implicitHeight + 14
            radius: 0
            color: vpnHover.hovered ? Theme.surfaceHover : Theme.surface
            border.width: 1
            border.color: isActive ? Theme.primary : Theme.muted

            Behavior on color { ColorAnimation { duration: 120 } }
            HoverHandler { id: vpnHover }

            RowLayout {
                id: vpnRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 10

                Text {
                    Layout.preferredWidth: 22
                    text: "󰦝"
                    color: vpnRoot.isActive ? Theme.primary : Theme.textSecondary
                    font {
                        family: Theme.font
                        pixelSize: 17
                    }
                    horizontalAlignment: Text.AlignHCenter
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: vpnRoot.vpnTitle
                        color: Theme.text
                        elide: Text.ElideRight
                        font {
                            family: Theme.font
                            pixelSize: 12
                            bold: vpnRoot.isActive
                        }
                    }

                    Text {
                        text: vpnRoot.isBusy
                            ? (vpnRoot.isActive ? "Disconnecting..." : "Connecting...")
                            : (vpnRoot.isActive ? "Active" : vpnRoot.inactiveLabel)
                        color: vpnRoot.isActive ? Theme.primary : Theme.textSecondary
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }
                    }
                }

                ActionButton {
                    text: vpnRoot.isActive ? "Disconnect" : "Connect"
                    idleColor: Theme.background
                    enabled: !vpnRoot.isBusy
                    horizontalPadding: 14
                    onClicked: vpnRoot.toggled()
                }
            }
        }

        ColumnLayout {
            id: vpnSection
            Layout.fillWidth: true
            visible: Services.Network.hasVpns
            spacing: 6

            VpnCard {
                visible: Services.Network.wgAvailable
                vpnTitle: "WireGuard (wg0)"
                inactiveLabel: "Inactive"
                isActive: Services.Network.wgActive
                isBusy: Services.Network.wgBusy
                onToggled: Services.Network.toggleWireguard()
            }

            Repeater {
                model: Services.Network.nmVpns

                delegate: VpnCard {
                    required property var modelData
                    vpnTitle: modelData.name
                    inactiveLabel: "VPN"
                    isActive: modelData.active
                    isBusy: !!Services.Network.busyVpns[modelData.name]
                    onToggled: Services.Network.toggleNmVpn(modelData.name, modelData.active)
                }
            }
        }

        // Wi-Fi section header
        RowLayout {
            id: wifiSectionHeader
            Layout.fillWidth: true
            visible: Services.Network.wifiAvailable
            spacing: 8

            Text {
                text: "Wi-Fi Networks"
                color: Theme.textSecondary
                font {
                    family: Theme.font
                    pixelSize: 12
                    bold: true
                }
            }

            StatusBadge {
                visible: Services.Network.wifiEnabled && Services.Network.wifiNetworks.length > 0
                text: String(root.filteredWifiNetworks.length)
                fillColor: Theme.surface
                badgeHeight: 18
                horizontalPadding: 10
            }

            Item { Layout.fillWidth: true }

            ActionButton {
                visible: Services.Network.wifiEnabled && Services.Network.wifiHardwareEnabled
                text: "+ Hidden"
                active: Services.Network.hiddenFormOpen
                buttonHeight: 22
                fontSize: 10
                onClicked: Services.Network.toggleHiddenForm()
            }
        }

        // Inline hidden network form
        Rectangle {
            id: hiddenFormCard
            Layout.fillWidth: true
            visible: Services.Network.wifiAvailable
                && Services.Network.wifiEnabled
                && Services.Network.wifiHardwareEnabled
                && Services.Network.hiddenFormOpen
            implicitHeight: hiddenFormCol.implicitHeight + 16
            radius: 0
            color: Theme.surface
            border.width: 1
            border.color: Theme.secondary

            ColumnLayout {
                id: hiddenFormCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 6

                Text {
                    text: "Connect to hidden network"
                    color: Theme.text
                    font {
                        family: Theme.font
                        pixelSize: 11
                        bold: true
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: 0
                    color: Theme.background
                    border.width: 1
                    border.color: hiddenSsidInput.activeFocus ? Theme.primary : Theme.muted
                    clip: true

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        visible: hiddenSsidInput.text.length === 0
                        text: "Network name (SSID)"
                        color: Theme.inactive
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }
                    }

                    TextInput {
                        id: hiddenSsidInput
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.background
                        clip: true
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }
                        onAccepted: hiddenPassField.focusInput()
                        Keys.onEscapePressed: event => {
                            Services.Network.hiddenFormOpen = false
                            root.forceActiveFocus()
                            event.accepted = true
                        }
                    }
                }

                PasswordField {
                    id: hiddenPassField
                    Layout.fillWidth: true
                    placeholder: "Password (optional)"
                    onAccepted: root.submitHiddenNetwork()
                    onEscapePressed: {
                        Services.Network.hiddenFormOpen = false
                        root.forceActiveFocus()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Item { Layout.fillWidth: true }

                    ActionButton {
                        text: "Cancel"
                        idleColor: Theme.background
                        hoverBorderColor: Theme.secondary
                        horizontalPadding: 14
                        onClicked: Services.Network.hiddenFormOpen = false
                    }

                    ActionButton {
                        text: Services.Network.hiddenConnecting ? "Connecting..." : "Connect"
                        primary: true
                        enabled: hiddenSsidInput.text.trim() !== "" && !Services.Network.hiddenConnecting
                        horizontalPadding: 16
                        onClicked: root.submitHiddenNetwork()
                    }
                }
            }
        }

        SearchField {
            id: filterBar
            Layout.fillWidth: true
            placeholder: "Filter networks..."
            visible: Services.Network.wifiAvailable
                && Services.Network.wifiEnabled
                && Services.Network.wifiHardwareEnabled
                && Services.Network.wifiNetworks.length > 0
            onEscapePressed: Services.Network.closeMenu()
        }

        // Wi-Fi list / empty / disabled state
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: Services.Network.wifiAvailable

            ListView {
                id: wifiList
                anchors.fill: parent
                spacing: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.filteredWifiNetworks
                visible: Services.Network.wifiEnabled
                    && Services.Network.wifiHardwareEnabled
                    && root.filteredWifiNetworks.length > 0

                delegate: NetworkItem {
                    required property var modelData
                    network: modelData
                    cardWidth: wifiList.width
                    ipAddress: modelData && modelData.connected && Services.Network.wifiDevice
                        ? Services.Network.ipForDevice(Services.Network.wifiDevice.name)
                        : ""
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 8
                visible: !Services.Network.wifiHardwareEnabled
                    || !Services.Network.wifiEnabled
                    || root.filteredWifiNetworks.length === 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: {
                        if (!Services.Network.wifiHardwareEnabled)
                            return "󰤮"
                        if (!Services.Network.wifiEnabled)
                            return "󰤭"
                        if (Services.Network.rescanning)
                            return "󰤨"
                        return "󰤯"
                    }
                    color: Theme.inactive
                    font {
                        family: Theme.font
                        pixelSize: 28
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: {
                        if (!Services.Network.wifiHardwareEnabled)
                            return "Wi-Fi disabled by hardware switch"
                        if (!Services.Network.wifiEnabled)
                            return "Wi-Fi is turned off"
                        if (filterBar.text.trim() !== "")
                            return "No matching networks"
                        if (Services.Network.rescanning)
                            return "Scanning for networks..."
                        return "No networks found"
                    }
                    color: Theme.textSecondary
                    font {
                        family: Theme.font
                        pixelSize: 12
                    }
                }

                ActionButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: Services.Network.wifiHardwareEnabled && !Services.Network.wifiEnabled
                    text: "Enable Wi-Fi"
                    primary: true
                    buttonHeight: 26
                    horizontalPadding: 18
                    onClicked: Services.Network.toggleWifi()
                }
            }
        }

        // No network devices at all
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !Services.Network.ethernetAvailable && !Services.Network.wifiAvailable

            Column {
                anchors.centerIn: parent
                spacing: 8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "󰌙"
                    color: Theme.inactive
                    font {
                        family: Theme.font
                        pixelSize: 28
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No network devices found"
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
