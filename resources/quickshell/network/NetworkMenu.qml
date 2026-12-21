import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../services" as Services

Scope {
    id: root

    property string filterQuery: ""
    property bool showHiddenPassword: false

    readonly property var filteredWifiNetworks: {
        const list = Services.Network.wifiNetworks
        const q = filterQuery.trim().toLowerCase()
        if (!q)
            return list
        return list.filter(n => n && (n.name || "").toLowerCase().includes(q))
    }

    Connections {
        target: Services.Network
        function onMenuOpenChanged() {
            if (!Services.Network.menuOpen) {
                root.filterQuery = ""
                root.showHiddenPassword = false
            }
        }
        function onHiddenFormOpenChanged() {
            if (!Services.Network.hiddenFormOpen) {
                root.showHiddenPassword = false
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: menuWindow
            required property var modelData

            readonly property bool targeted: Services.Network.isMenuScreen(modelData.name)
            readonly property bool barAtBottom: Config.barPosition === "bottom"
            readonly property int topGap: 12
            readonly property int bottomGap: 12
            readonly property int maxPanelHeight: Math.max(240, Math.min(640, height - topGap - bottomGap))

            screen: modelData
            visible: targeted && Services.Network.menuOpen

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            margins.top: Config.barPosition === "top" ? Theme.barHeight : 0
            margins.bottom: Config.barPosition === "bottom" ? Theme.barHeight : 0

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:network-menu"
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            onVisibleChanged: {
                if (visible) {
                    filterInput.text = ""
                    hiddenSsidInput.text = ""
                    hiddenPassInput.text = ""
                    keyScope.forceActiveFocus()
                }
            }

            Connections {
                target: Services.Network
                function onHiddenFormOpenChanged() {
                    if (menuWindow.visible && Services.Network.hiddenFormOpen) {
                        hiddenSsidInput.text = ""
                        hiddenPassInput.text = ""
                        Qt.callLater(() => hiddenSsidInput.forceActiveFocus())
                    }
                }
            }

            FocusScope {
                id: keyScope
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: {
                    if (Services.Network.promptingSsid !== "") {
                        Services.Network.cancelPasswordPrompt()
                        keyScope.forceActiveFocus()
                    } else if (Services.Network.hiddenFormOpen) {
                        Services.Network.hiddenFormOpen = false
                        keyScope.forceActiveFocus()
                    } else if (filterInput.text.length > 0) {
                        filterInput.text = ""
                        keyScope.forceActiveFocus()
                    } else {
                        Services.Network.closeMenu()
                    }
                }

                // Transparent click-outside backdrop
                MouseArea {
                    anchors.fill: parent
                    onClicked: Services.Network.closeMenu()
                }

                // Network menu panel
                Rectangle {
                    id: panel

                    readonly property int wifiListDesiredHeight: {
                        if (!Services.Network.wifiAvailable)
                            return 0
                        if (!Services.Network.wifiHardwareEnabled || !Services.Network.wifiEnabled || root.filteredWifiNetworks.length === 0)
                            return 112
                        return Math.max(66, Math.min(340, wifiList.contentHeight))
                    }

                    readonly property int noDevicesHeight: (!Services.Network.ethernetAvailable && !Services.Network.wifiAvailable) ? 112 : 0

                    readonly property int desiredHeight:
                        24
                        + headerRow.implicitHeight
                        + 10 + 1
                        + (globalErrorBanner.visible ? 10 + globalErrorBanner.implicitHeight : 0)
                        + (wiredSection.visible ? 10 + wiredSection.implicitHeight : 0)
                        + (vpnSection.visible ? 10 + vpnSection.implicitHeight : 0)
                        + (wifiSectionHeader.visible ? 10 + wifiSectionHeader.implicitHeight : 0)
                        + (hiddenFormCard.visible ? 10 + hiddenFormCard.implicitHeight : 0)
                        + (filterBar.visible ? 10 + filterBar.implicitHeight : 0)
                        + (Services.Network.wifiAvailable ? 10 + wifiListDesiredHeight : 0)
                        + (noDevicesHeight > 0 ? 10 + noDevicesHeight : 0)

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.bottom: menuWindow.barAtBottom ? parent.bottom : undefined
                    anchors.bottomMargin: menuWindow.bottomGap
                    anchors.top: menuWindow.barAtBottom ? undefined : parent.top
                    anchors.topMargin: menuWindow.topGap

                    width: Config.networkMenuWidth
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
                        id: mainLayout
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        // Header bar
                        RowLayout {
                            id: headerRow
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Network"
                                color: Theme.text
                                font {
                                    family: Theme.font
                                    pixelSize: 14
                                    bold: true
                                }
                            }

                            Rectangle {
                                visible: Services.Network.connectivityBadge !== ""
                                implicitWidth: connBadgeText.implicitWidth + 10
                                implicitHeight: 20
                                radius: 0
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.critical

                                Text {
                                    id: connBadgeText
                                    anchors.centerIn: parent
                                    text: Services.Network.connectivityBadge
                                    color: Theme.critical
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                        bold: true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Rescan button
                            Rectangle {
                                visible: Services.Network.wifiAvailable && Services.Network.wifiEnabled && Services.Network.wifiHardwareEnabled
                                implicitWidth: scanRow.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                opacity: Services.Network.rescanning ? 0.65 : 1.0
                                color: scanMouse.containsMouse && !Services.Network.rescanning
                                    ? Theme.surfaceHover
                                    : Theme.surface
                                border.width: 1
                                border.color: scanMouse.containsMouse && !Services.Network.rescanning
                                    ? Theme.primary
                                    : Theme.muted

                                Row {
                                    id: scanRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: "󰑐"
                                        color: Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 14
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: Services.Network.rescanning ? "Scanning" : "Scan"
                                        color: Theme.text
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
                                    enabled: !Services.Network.rescanning
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Services.Network.rescanWifi()
                                }
                            }

                            // Wi-Fi toggle button
                            Rectangle {
                                visible: Services.Network.wifiAvailable
                                readonly property bool hwOn: Services.Network.wifiHardwareEnabled
                                readonly property bool isOn: hwOn && Services.Network.wifiEnabled

                                implicitWidth: wifiToggleRow.implicitWidth + 12
                                implicitHeight: 24
                                radius: 0
                                opacity: hwOn ? 1.0 : 0.45
                                color: isOn
                                    ? Theme.secondary
                                    : (wifiToggleMouse.containsMouse && hwOn ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: isOn ? Theme.secondary : Theme.muted

                                Row {
                                    id: wifiToggleRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: !Services.Network.wifiHardwareEnabled
                                            ? "󰤮"
                                            : (Services.Network.wifiEnabled ? "󰤨" : "󰤭")
                                        color: Services.Network.wifiEnabled && Services.Network.wifiHardwareEnabled
                                            ? Theme.background
                                            : Theme.text
                                        font {
                                            family: Theme.font
                                            pixelSize: 15
                                        }
                                        anchors.verticalCenter: parent.verticalCenter
                                    }

                                    Text {
                                        text: Services.Network.wifiHardwareEnabled ? "Wi-Fi" : "HW Off"
                                        color: Services.Network.wifiEnabled && Services.Network.wifiHardwareEnabled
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
                                    id: wifiToggleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: Services.Network.wifiHardwareEnabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: Services.Network.toggleWifi()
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
                                    onClicked: Services.Network.closeMenu()
                                }
                            }
                        }

                        // Divider
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.muted
                        }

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

                                Item {
                                    Layout.preferredWidth: 18
                                    Layout.preferredHeight: 18

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: dismissErrMouse.containsMouse ? Theme.text : Theme.textSecondary
                                        font {
                                            family: Theme.font
                                            pixelSize: 14
                                            bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: dismissErrMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Services.Network.clearError()
                                    }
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
                                    readonly property bool ipCopied: devIp !== "" && Services.Network.copiedValue === devIp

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

                                                Rectangle {
                                                    visible: wiredCard.devName !== ""
                                                    implicitWidth: ifaceText.implicitWidth + 8
                                                    implicitHeight: 16
                                                    radius: 0
                                                    color: Theme.background
                                                    border.width: 1
                                                    border.color: wiredCard.devConnected ? Theme.primary : Theme.muted

                                                    Text {
                                                        id: ifaceText
                                                        anchors.centerIn: parent
                                                        text: wiredCard.devName
                                                        color: wiredCard.devConnected ? Theme.primary : Theme.textSecondary
                                                        font {
                                                            family: Theme.font
                                                            pixelSize: 10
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

                                                Text {
                                                    text: {
                                                        if (wiredCard.devConnected) {
                                                            return wiredCard.devSpeed > 0
                                                                ? `${wiredCard.devSpeed} Mbps`
                                                                : "Connected"
                                                        }
                                                        if (!wiredCard.devHasLink)
                                                            return "Cable unplugged"
                                                        return "Disconnected"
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
                                                        onClicked: Services.Network.copyText(wiredCard.devIp)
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

                        // VPN section (WireGuard wg0 + NM VPN profiles, only shown if present)
                        ColumnLayout {
                            id: vpnSection
                            Layout.fillWidth: true
                            visible: Services.Network.hasVpns
                            spacing: 6

                            // Systemd wg-quick-wg0 card
                            Rectangle {
                                visible: Services.Network.wgAvailable
                                Layout.fillWidth: true
                                implicitHeight: wgRow.implicitHeight + 14
                                radius: 0
                                color: wgHover.hovered ? Theme.surfaceHover : Theme.surface
                                border.width: 1
                                border.color: Services.Network.wgActive ? Theme.primary : Theme.muted

                                Behavior on color { ColorAnimation { duration: 120 } }

                                HoverHandler { id: wgHover }

                                RowLayout {
                                    id: wgRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        Layout.preferredWidth: 22
                                        text: "󰦝"
                                        color: Services.Network.wgActive ? Theme.primary : Theme.textSecondary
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
                                            text: "WireGuard (wg0)"
                                            color: Theme.text
                                            elide: Text.ElideRight
                                            font {
                                                family: Theme.font
                                                pixelSize: 12
                                                bold: Services.Network.wgActive
                                            }
                                        }

                                        Text {
                                            text: Services.Network.wgBusy
                                                ? (Services.Network.wgActive ? "Disconnecting..." : "Connecting...")
                                                : (Services.Network.wgActive ? "Active" : "Inactive")
                                            color: Services.Network.wgActive ? Theme.primary : Theme.textSecondary
                                            font {
                                                family: Theme.font
                                                pixelSize: 11
                                            }
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: wgBtnText.implicitWidth + 14
                                        implicitHeight: 24
                                        radius: 0
                                        opacity: Services.Network.wgBusy ? 0.5 : 1.0
                                        color: Services.Network.wgActive
                                            ? (wgBtnMouse.containsMouse ? Theme.muted : Theme.background)
                                            : (wgBtnMouse.containsMouse ? Theme.secondary : Theme.background)
                                        border.width: 1
                                        border.color: wgBtnMouse.containsMouse ? Theme.primary : Theme.muted

                                        Text {
                                            id: wgBtnText
                                            anchors.centerIn: parent
                                            text: Services.Network.wgActive ? "Disconnect" : "Connect"
                                            color: (!Services.Network.wgActive && wgBtnMouse.containsMouse)
                                                ? Theme.background
                                                : Theme.text
                                            font {
                                                family: Theme.font
                                                pixelSize: 11
                                                bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: wgBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: !Services.Network.wgBusy
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: Services.Network.toggleWireguard()
                                        }
                                    }
                                }
                            }

                            // NetworkManager VPN profiles
                            Repeater {
                                model: Services.Network.nmVpns

                                delegate: Rectangle {
                                    id: vpnCard
                                    required property var modelData
                                    readonly property bool isBusy: !!Services.Network.busyVpns[modelData.name]

                                    Layout.fillWidth: true
                                    implicitHeight: nmVpnRow.implicitHeight + 14
                                    radius: 0
                                    color: nmVpnHover.hovered ? Theme.surfaceHover : Theme.surface
                                    border.width: 1
                                    border.color: modelData.active ? Theme.primary : Theme.muted

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    HoverHandler { id: nmVpnHover }

                                    RowLayout {
                                        id: nmVpnRow
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10

                                        Text {
                                            Layout.preferredWidth: 22
                                            text: "󰦝"
                                            color: vpnCard.modelData.active ? Theme.primary : Theme.textSecondary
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
                                                text: vpnCard.modelData.name
                                                color: Theme.text
                                                elide: Text.ElideRight
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 12
                                                    bold: vpnCard.modelData.active
                                                }
                                            }

                                            Text {
                                                text: vpnCard.isBusy
                                                    ? (vpnCard.modelData.active ? "Disconnecting..." : "Connecting...")
                                                    : (vpnCard.modelData.active ? "Active" : "VPN")
                                                color: vpnCard.modelData.active ? Theme.primary : Theme.textSecondary
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 11
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: nmVpnBtnText.implicitWidth + 14
                                            implicitHeight: 24
                                            radius: 0
                                            opacity: vpnCard.isBusy ? 0.5 : 1.0
                                            color: nmVpnBtnMouse.containsMouse ? Theme.muted : Theme.background
                                            border.width: 1
                                            border.color: nmVpnBtnMouse.containsMouse ? Theme.primary : Theme.muted

                                            Text {
                                                id: nmVpnBtnText
                                                anchors.centerIn: parent
                                                text: vpnCard.modelData.active ? "Disconnect" : "Connect"
                                                color: Theme.text
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 11
                                                    bold: true
                                                }
                                            }

                                            MouseArea {
                                                id: nmVpnBtnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !vpnCard.isBusy
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: Services.Network.toggleNmVpn(vpnCard.modelData.name, vpnCard.modelData.active)
                                            }
                                        }
                                    }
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

                            Rectangle {
                                visible: Services.Network.wifiEnabled && Services.Network.wifiNetworks.length > 0
                                implicitWidth: wifiCountText.implicitWidth + 10
                                implicitHeight: 18
                                radius: 0
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.muted

                                Text {
                                    id: wifiCountText
                                    anchors.centerIn: parent
                                    text: String(root.filteredWifiNetworks.length)
                                    color: Theme.primary
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                        bold: true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Hidden network toggle button
                            Rectangle {
                                visible: Services.Network.wifiEnabled && Services.Network.wifiHardwareEnabled
                                implicitWidth: hiddenToggleText.implicitWidth + 12
                                implicitHeight: 22
                                radius: 0
                                color: Services.Network.hiddenFormOpen
                                    ? Theme.secondary
                                    : (hiddenToggleMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                border.width: 1
                                border.color: Services.Network.hiddenFormOpen
                                    ? Theme.secondary
                                    : (hiddenToggleMouse.containsMouse ? Theme.primary : Theme.muted)

                                Text {
                                    id: hiddenToggleText
                                    anchors.centerIn: parent
                                    text: "+ Hidden"
                                    color: Services.Network.hiddenFormOpen ? Theme.background : Theme.text
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                        bold: true
                                    }
                                }

                                MouseArea {
                                    id: hiddenToggleMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Services.Network.toggleHiddenForm()
                                }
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

                                // SSID input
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
                                        onAccepted: hiddenPassInput.forceActiveFocus()
                                        Keys.onEscapePressed: event => {
                                            Services.Network.hiddenFormOpen = false
                                            keyScope.forceActiveFocus()
                                            event.accepted = true
                                        }
                                    }
                                }

                                // Optional password input
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: 0
                                    color: Theme.background
                                    border.width: 1
                                    border.color: hiddenPassInput.activeFocus ? Theme.primary : Theme.muted
                                    clip: true

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 4
                                        spacing: 4

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: hiddenPassInput.text.length === 0
                                                text: "Password (optional)"
                                                color: Theme.inactive
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 11
                                                }
                                            }

                                            TextInput {
                                                id: hiddenPassInput
                                                anchors.fill: parent
                                                verticalAlignment: TextInput.AlignVCenter
                                                echoMode: root.showHiddenPassword ? TextInput.Normal : TextInput.Password
                                                color: Theme.text
                                                selectionColor: Theme.primary
                                                selectedTextColor: Theme.background
                                                clip: true
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 11
                                                }
                                                onAccepted: {
                                                    if (hiddenSsidInput.text.trim() !== "") {
                                                        const s = hiddenSsidInput.text
                                                        const p = hiddenPassInput.text
                                                        hiddenPassInput.text = ""
                                                        Services.Network.connectHiddenNetwork(s, p)
                                                    }
                                                }
                                                Keys.onEscapePressed: event => {
                                                    Services.Network.hiddenFormOpen = false
                                                    keyScope.forceActiveFocus()
                                                    event.accepted = true
                                                }
                                            }
                                        }

                                        Item {
                                            Layout.preferredWidth: 20
                                            Layout.preferredHeight: 20

                                            Text {
                                                anchors.centerIn: parent
                                                text: root.showHiddenPassword ? "󰈉" : "󰈈"
                                                color: hiddenEyeMouse.containsMouse ? Theme.text : Theme.textSecondary
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 13
                                                }
                                            }

                                            MouseArea {
                                                id: hiddenEyeMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.showHiddenPassword = !root.showHiddenPassword
                                            }
                                        }
                                    }
                                }

                                // Hidden form buttons
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Item { Layout.fillWidth: true }

                                    Rectangle {
                                        implicitWidth: hiddenCancelText.implicitWidth + 14
                                        implicitHeight: 24
                                        radius: 0
                                        color: hiddenCancelMouse.containsMouse ? Theme.surfaceHover : Theme.background
                                        border.width: 1
                                        border.color: hiddenCancelMouse.containsMouse ? Theme.secondary : Theme.muted

                                        Text {
                                            id: hiddenCancelText
                                            anchors.centerIn: parent
                                            text: "Cancel"
                                            color: Theme.text
                                            font {
                                                family: Theme.font
                                                pixelSize: 11
                                                bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: hiddenCancelMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Services.Network.hiddenFormOpen = false
                                        }
                                    }

                                    Rectangle {
                                        id: hiddenConnectBtn
                                        readonly property bool canConnect: hiddenSsidInput.text.trim() !== "" && !Services.Network.hiddenConnecting

                                        implicitWidth: hiddenConnectText.implicitWidth + 16
                                        implicitHeight: 24
                                        radius: 0
                                        opacity: canConnect ? 1.0 : 0.45
                                        color: canConnect
                                            ? (hiddenConnectMouse.containsMouse ? Theme.secondary : Theme.primary)
                                            : Theme.background
                                        border.width: 1
                                        border.color: canConnect ? Theme.primary : Theme.muted

                                        Text {
                                            id: hiddenConnectText
                                            anchors.centerIn: parent
                                            text: Services.Network.hiddenConnecting ? "Connecting..." : "Connect"
                                            color: hiddenConnectBtn.canConnect ? Theme.background : Theme.textSecondary
                                            font {
                                                family: Theme.font
                                                pixelSize: 11
                                                bold: true
                                            }
                                        }

                                        MouseArea {
                                            id: hiddenConnectMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: hiddenConnectBtn.canConnect
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: {
                                                const s = hiddenSsidInput.text
                                                const p = hiddenPassInput.text
                                                hiddenPassInput.text = ""
                                                Services.Network.connectHiddenNetwork(s, p)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Filter bar (when Wi-Fi enabled and networks exist)
                        Rectangle {
                            id: filterBar
                            Layout.fillWidth: true
                            implicitHeight: 28
                            Layout.preferredHeight: 28
                            visible: Services.Network.wifiAvailable
                                && Services.Network.wifiEnabled
                                && Services.Network.wifiHardwareEnabled
                                && Services.Network.wifiNetworks.length > 0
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
                                        text: "Filter networks..."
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
                                                Services.Network.closeMenu()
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

                            // Disabled / empty Wi-Fi states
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
                                        if (root.filterQuery.trim() !== "")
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

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: Services.Network.wifiHardwareEnabled && !Services.Network.wifiEnabled
                                    implicitWidth: enableWifiLabel.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 0
                                    color: enableWifiMouse.containsMouse ? Theme.secondary : Theme.primary
                                    border.width: 1
                                    border.color: Theme.primary

                                    Text {
                                        id: enableWifiLabel
                                        anchors.centerIn: parent
                                        text: "Enable Wi-Fi"
                                        color: Theme.background
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                            bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: enableWifiMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Services.Network.toggleWifi()
                                    }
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
            }
        }
    }
}
