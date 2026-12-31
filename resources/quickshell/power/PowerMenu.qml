pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"
import "../components"
import "../services" as Services

Scope {
    id: root

    readonly property bool open: Services.ShellUtils.powerMenuOpen
    property int selectedIndex: 0
    property string confirmId: ""

    readonly property var actions: [
        { id: "lock", label: "Lock", icon: "", key: "L", confirm: false, danger: false },
        { id: "suspend", label: "Suspend", icon: "󰤄", key: "S", confirm: false, danger: false },
        { id: "hibernate", label: "Hibernate", icon: "󰋊", key: "H", confirm: false, danger: false },
        { id: "logout", label: "Logout", icon: "󰍃", key: "E", confirm: true, danger: false },
        { id: "reboot", label: "Reboot", icon: "󰜉", key: "R", confirm: true, danger: true },
        { id: "poweroff", label: "Shutdown", icon: "", key: "P", confirm: true, danger: true }
    ]

    onOpenChanged: {
        if (open) {
            selectedIndex = 0
            confirmId = ""
        } else {
            confirmId = ""
        }
    }

    function close() {
        Services.ShellUtils.closePowerMenu()
    }

    function triggerAction(action) {
        if (!action)
            return
        if (action.confirm && root.confirmId !== action.id) {
            root.confirmId = action.id
            const idx = root.actions.findIndex(a => a.id === action.id)
            if (idx >= 0)
                root.selectedIndex = idx
            return
        }

        root.close()

        switch (action.id) {
        case "lock":
            Services.ShellUtils.requestLock()
            break
        case "suspend":
            Quickshell.execDetached(["systemctl", "suspend"])
            break
        case "hibernate":
            Quickshell.execDetached(["systemctl", "hibernate"])
            break
        case "logout":
            Quickshell.execDetached([
                "sh", "-c",
                "if [ -n \"${XDG_SESSION_ID:-}\" ]; then loginctl terminate-session \"$XDG_SESSION_ID\"; else loginctl terminate-user \"$USER\"; fi"
            ])
            break
        case "reboot":
            Quickshell.execDetached(["systemctl", "reboot"])
            break
        case "poweroff":
            Quickshell.execDetached(["systemctl", "poweroff"])
            break
        }
    }

    function handleKey(event) {
        const cols = 3
        const count = root.actions.length

        if (event.key === Qt.Key_Escape) {
            if (root.confirmId !== "")
                root.confirmId = ""
            else
                root.close()
            event.accepted = true
            return
        }

        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.triggerAction(root.actions[root.selectedIndex])
            event.accepted = true
            return
        }

        if (event.key === Qt.Key_Left) {
            root.confirmId = ""
            root.selectedIndex = (root.selectedIndex - 1 + count) % count
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Right) {
            root.confirmId = ""
            root.selectedIndex = (root.selectedIndex + 1) % count
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Up) {
            root.confirmId = ""
            root.selectedIndex = (root.selectedIndex - cols + count) % count
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Down) {
            root.confirmId = ""
            root.selectedIndex = (root.selectedIndex + cols) % count
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Tab) {
            root.confirmId = ""
            root.selectedIndex = (root.selectedIndex + 1) % count
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Backtab) {
            root.confirmId = ""
            root.selectedIndex = (root.selectedIndex - 1 + count) % count
            event.accepted = true
            return
        }

        const keyText = (event.text || "").toUpperCase()
        if (keyText.length === 1) {
            const match = root.actions.find(a => a.key === keyText)
            if (match) {
                root.triggerAction(match)
                event.accepted = true
            }
        }
    }

    IpcHandler {
        target: "power"

        function toggle(): void { Services.ShellUtils.togglePowerMenu("") }
        function open(): void { Services.ShellUtils.openPowerMenu("") }
        function close(): void { Services.ShellUtils.closePowerMenu() }
        function status(): string { return root.open ? "open" : "closed" }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: powerWindow
            required property var modelData

            readonly property bool targeted: root.open && Services.ShellUtils.isPowerMenuScreen(modelData.name)

            screen: modelData
            visible: targeted

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:power-menu"
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            onVisibleChanged: {
                if (visible)
                    focusScope.forceActiveFocus()
            }

            FocusScope {
                id: focusScope
                anchors.fill: parent
                focus: true

                Keys.onPressed: event => root.handleKey(event)

                // Dimmed click-outside backdrop
                Rectangle {
                    anchors.fill: parent
                    color: "#99000000"

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.close()
                    }
                }

                Rectangle {
                    id: panel
                    anchors.centerIn: parent
                    width: 420
                    height: panelLayout.implicitHeight + 28
                    radius: 0
                    color: Theme.background
                    border.width: 2
                    border.color: Theme.secondary

                    // Swallow clicks inside the panel
                    MouseArea {
                        anchors.fill: parent
                    }

                    ColumnLayout {
                        id: panelLayout
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: 14
                        }
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "Power"
                                color: Theme.text
                                font {
                                    family: Theme.font
                                    pixelSize: 14
                                    bold: true
                                }
                            }

                            Item { Layout.fillWidth: true }

                            IconButton {
                                icon: "×"
                                frameless: true
                                bold: true
                                buttonWidth: 22
                                buttonHeight: 24
                                iconSize: 16
                                onClicked: root.close()
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.muted
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            rowSpacing: 10
                            columnSpacing: 10

                            Repeater {
                                model: root.actions

                                delegate: Rectangle {
                                    id: tile
                                    required property var modelData
                                    required property int index

                                    readonly property bool selected: root.selectedIndex === index
                                    readonly property bool confirming: root.confirmId === modelData.id
                                    readonly property bool hovered: tileMouse.containsMouse

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 88
                                    radius: 0

                                    color: {
                                        if (confirming)
                                            return Theme.secondary
                                        if (hovered || selected)
                                            return Theme.surfaceHover
                                        return Theme.surface
                                    }

                                    border.width: (selected || confirming) ? 2 : 1
                                    border.color: {
                                        if (confirming)
                                            return Theme.critical
                                        if (selected)
                                            return modelData.danger ? Theme.critical : Theme.primary
                                        if (hovered)
                                            return Theme.secondary
                                        return Theme.muted
                                    }

                                    Behavior on color { ColorAnimation { duration: 100 } }
                                    Behavior on border.color { ColorAnimation { duration: 100 } }

                                    Text {
                                        anchors {
                                            top: parent.top
                                            right: parent.right
                                            topMargin: 5
                                            rightMargin: 7
                                        }
                                        text: tile.modelData.key
                                        color: tile.confirming ? Theme.background : Theme.inactive
                                        font {
                                            family: Theme.font
                                            pixelSize: 10
                                            bold: true
                                        }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: tile.modelData.icon
                                            color: {
                                                if (tile.confirming)
                                                    return Theme.background
                                                if (tile.modelData.danger && (tile.selected || tile.hovered))
                                                    return Theme.critical
                                                return (tile.selected || tile.hovered) ? Theme.primary : Theme.text
                                            }
                                            font {
                                                family: Theme.font
                                                pixelSize: 26
                                            }
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: tile.confirming ? "Confirm?" : tile.modelData.label
                                            color: tile.confirming ? Theme.background : Theme.text
                                            font {
                                                family: Theme.font
                                                pixelSize: 12
                                                bold: true
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: tileMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            if (root.confirmId === "")
                                                root.selectedIndex = tile.index
                                        }
                                        onClicked: root.triggerAction(tile.modelData)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: {
                                if (root.confirmId !== "") {
                                    const act = root.actions.find(a => a.id === root.confirmId)
                                    return `Press Enter or click again to ${(act ? act.label : root.confirmId).toLowerCase()} · Esc to cancel`
                                }
                                return "Arrows / shortcut key · Enter to run · Esc to close"
                            }
                            color: root.confirmId !== "" ? Theme.critical : Theme.textSecondary
                            font {
                                family: Theme.font
                                pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }
}
