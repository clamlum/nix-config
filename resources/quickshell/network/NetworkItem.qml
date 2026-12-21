import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../"
import "../services" as Services

Rectangle {
    id: root

    required property var network
    property int cardWidth: 328
    property string ipAddress: ""

    readonly property bool isConnected: network?.connected ?? false
    readonly property bool isConnecting: network ? network.state === ConnectionState.Connecting : false
    readonly property bool isDisconnecting: network ? network.state === ConnectionState.Disconnecting : false
    readonly property bool isKnown: network?.known ?? false
    readonly property bool isBusy: isConnecting || isDisconnecting
    readonly property int strength: network ? Math.round((network.signalStrength || 0) * 100) : 0
    readonly property int security: network ? network.security : WifiSecurityType.Unknown
    readonly property bool isSecured: !Services.Network.isOpenSecurity(security)
    readonly property string secLabel: Services.Network.securityLabel(security)
    readonly property bool prompting: network ? Services.Network.promptingSsid === network.name : false
    readonly property string rowError: (network && Services.Network.errorSsid === network.name)
        ? Services.Network.errorMessage
        : ""
    readonly property bool ipCopied: ipAddress !== "" && Services.Network.copiedValue === ipAddress

    property bool showPassword: false

    readonly property string statusBadgeText: {
        if (isConnected)
            return "Connected"
        if (isConnecting)
            return "Connecting"
        if (isDisconnecting)
            return "Disconnecting"
        if (isKnown)
            return "Saved"
        return ""
    }

    readonly property color statusBadgeColor: {
        if (isConnected)
            return Theme.primary
        if (isConnecting)
            return Theme.secondary
        return Theme.textSecondary
    }

    readonly property color statusBadgeBorder: {
        if (isConnected)
            return Theme.primary
        if (isConnecting)
            return Theme.secondary
        return Theme.muted
    }

    width: cardWidth
    implicitWidth: cardWidth
    implicitHeight: contentCol.implicitHeight + 16

    radius: 0
    color: (prompting || rowHover.hovered) ? Theme.surfaceHover : Theme.surface
    border.width: 1
    border.color: {
        if (rowError !== "")
            return Theme.critical
        if (isConnected)
            return Theme.primary
        if (prompting || isConnecting || rowHover.hovered)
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

    onPromptingChanged: {
        if (prompting) {
            showPassword = false
            passwordInput.text = ""
            Qt.callLater(() => passwordInput.forceActiveFocus())
        } else {
            passwordInput.text = ""
        }
    }

    HoverHandler {
        id: rowHover
    }

    MouseArea {
        anchors.fill: parent
        enabled: !root.isBusy && !root.prompting
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!root.network)
                return
            if (root.isConnected)
                Services.Network.disconnectNetwork(root.network)
            else
                Services.Network.connectNetwork(root.network)
        }
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 8
        spacing: 8

        // Main network info row
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Signal icon
            Text {
                Layout.preferredWidth: 24
                Layout.alignment: Qt.AlignVCenter
                text: Services.Network.signalIcon(root.strength, root.isSecured)
                color: root.isConnected
                    ? Theme.primary
                    : (root.isConnecting ? Theme.secondary : Theme.text)
                font {
                    family: Theme.font
                    pixelSize: 20
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }

            // SSID & metadata
            ColumnLayout {
                id: infoCol
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredWidth: Math.ceil(implicitWidth) + 2
                        Layout.maximumWidth: Math.ceil(implicitWidth) + 2
                        text: root.network ? root.network.name : ""
                        color: Theme.text
                        elide: Text.ElideRight
                        font {
                            family: Theme.font
                            pixelSize: 13
                            bold: root.isConnected || root.isConnecting
                        }
                    }

                    Rectangle {
                        id: statusBadge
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

                    Text {
                        text: root.secLabel !== ""
                            ? `${root.secLabel} · ${root.strength}%`
                            : `${root.strength}%`
                        color: Theme.textSecondary
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }
                    }

                    Text {
                        visible: root.isConnected && root.ipAddress !== ""
                        Layout.fillWidth: true
                        Layout.preferredWidth: Math.ceil(implicitWidth) + 2
                        Layout.maximumWidth: Math.ceil(implicitWidth) + 2
                        text: root.ipCopied ? "· Copied" : `· ${root.ipAddress}`
                        color: root.ipCopied
                            ? Theme.primary
                            : (ipMouse.containsMouse ? Theme.text : Theme.textSecondary)
                        elide: Text.ElideRight
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }

                        MouseArea {
                            id: ipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Services.Network.copyText(root.ipAddress)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 0
                    }
                }
            }

            // Forget button (for saved networks)
            Rectangle {
                visible: root.isKnown && !root.isBusy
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
                        if (root.network)
                            Services.Network.forgetNetwork(root.network)
                    }
                }
            }
        }

        // Inline error message (when not prompting)
        Text {
            Layout.fillWidth: true
            visible: root.rowError !== "" && !root.prompting
            text: root.rowError
            color: Theme.critical
            wrapMode: Text.Wrap
            font {
                family: Theme.font
                pixelSize: 11
            }
        }

        // Inline password prompt
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.prompting
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.muted
            }

            Text {
                Layout.fillWidth: true
                visible: root.rowError !== ""
                text: root.rowError
                color: Theme.critical
                wrapMode: Text.Wrap
                font {
                    family: Theme.font
                    pixelSize: 11
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    radius: 0
                    color: Theme.background
                    border.width: 1
                    border.color: passwordInput.activeFocus ? Theme.primary : Theme.muted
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
                                visible: passwordInput.text.length === 0
                                text: "Enter password..."
                                color: Theme.inactive
                                font {
                                    family: Theme.font
                                    pixelSize: 11
                                }
                            }

                            TextInput {
                                id: passwordInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                color: Theme.text
                                selectionColor: Theme.primary
                                selectedTextColor: Theme.background
                                clip: true
                                font {
                                    family: Theme.font
                                    pixelSize: 11
                                }

                                onAccepted: {
                                    if (root.network && text.length > 0) {
                                        const pw = text
                                        text = ""
                                        Services.Network.connectWithPassword(root.network, pw)
                                    }
                                }

                                Keys.onEscapePressed: event => {
                                    text = ""
                                    Services.Network.cancelPasswordPrompt()
                                    event.accepted = true
                                }
                            }
                        }

                        // Toggle password visibility
                        Item {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20

                            Text {
                                anchors.centerIn: parent
                                text: root.showPassword ? "󰈉" : "󰈈"
                                color: eyeMouse.containsMouse ? Theme.text : Theme.textSecondary
                                font {
                                    family: Theme.font
                                    pixelSize: 13
                                }
                            }

                            MouseArea {
                                id: eyeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showPassword = !root.showPassword
                            }
                        }
                    }
                }

                // Join button
                Rectangle {
                    id: joinBtn
                    readonly property bool canJoin: passwordInput.text.length > 0

                    implicitWidth: joinLabel.implicitWidth + 14
                    implicitHeight: 28
                    radius: 0
                    opacity: canJoin ? 1.0 : 0.45
                    color: canJoin
                        ? (joinMouse.containsMouse ? Theme.secondary : Theme.primary)
                        : Theme.background
                    border.width: 1
                    border.color: canJoin ? Theme.primary : Theme.muted

                    Text {
                        id: joinLabel
                        anchors.centerIn: parent
                        text: "Join"
                        color: joinBtn.canJoin ? Theme.background : Theme.textSecondary
                        font {
                            family: Theme.font
                            pixelSize: 11
                            bold: true
                        }
                    }

                    MouseArea {
                        id: joinMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: joinBtn.canJoin
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (root.network && passwordInput.text.length > 0) {
                                const pw = passwordInput.text
                                passwordInput.text = ""
                                Services.Network.connectWithPassword(root.network, pw)
                            }
                        }
                    }
                }

                // Cancel prompt button
                Rectangle {
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 28
                    radius: 0
                    color: cancelPromptMouse.containsMouse ? Theme.muted : Theme.background
                    border.width: 1
                    border.color: cancelPromptMouse.containsMouse ? Theme.secondary : Theme.muted

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        color: cancelPromptMouse.containsMouse ? Theme.text : Theme.textSecondary
                        font {
                            family: Theme.font
                            pixelSize: 15
                            bold: true
                        }
                    }

                    MouseArea {
                        id: cancelPromptMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            passwordInput.text = ""
                            Services.Network.cancelPasswordPrompt()
                        }
                    }
                }
            }
        }
    }
}
