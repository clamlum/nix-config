pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "../"
import "../components"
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
    readonly property bool ipCopied: ipAddress !== "" && Services.ShellUtils.copiedValue === ipAddress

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

    function submitPassword() {
        if (root.network && passwordField.text.length > 0) {
            const pw = passwordField.text
            passwordField.clear()
            Services.Network.connectWithPassword(root.network, pw)
        }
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

    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 120 } }

    onPromptingChanged: {
        passwordField.showPassword = false
        passwordField.clear()
        if (prompting) {
            Qt.callLater(() => passwordField.focusInput())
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
                        text: root.network ? root.network.name : ""
                        color: Theme.text
                        elide: Text.ElideRight
                        font {
                            family: Theme.font
                            pixelSize: 13
                            bold: root.isConnected || root.isConnecting
                        }
                    }

                    StatusBadge {
                        visible: root.statusBadgeText !== ""
                        text: root.statusBadgeText
                        textColor: root.statusBadgeColor
                        borderColor: root.statusBadgeBorder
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
                            onClicked: Services.ShellUtils.copyText(root.ipAddress)
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 0
                    }
                }
            }

            IconButton {
                visible: root.isKnown && !root.isBusy
                Layout.alignment: Qt.AlignVCenter
                icon: "󰆴"
                danger: true
                onClicked: {
                    if (root.network)
                        Services.Network.forgetNetwork(root.network)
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

                PasswordField {
                    id: passwordField
                    Layout.fillWidth: true
                    onAccepted: root.submitPassword()
                    onEscapePressed: {
                        clear()
                        Services.Network.cancelPasswordPrompt()
                    }
                }

                ActionButton {
                    text: "Join"
                    primary: true
                    enabled: passwordField.text.length > 0
                    buttonHeight: 28
                    horizontalPadding: 14
                    onClicked: root.submitPassword()
                }

                IconButton {
                    icon: "×"
                    bold: true
                    buttonWidth: 26
                    buttonHeight: 28
                    iconSize: 15
                    onClicked: {
                        passwordField.clear()
                        Services.Network.cancelPasswordPrompt()
                    }
                }
            }
        }
    }
}
