pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth as Bluez

Singleton {
    id: root

    property bool menuOpen: false
    property string menuOutput: ""
    property int sortRevision: 0
    property string pendingConnectAddress: ""
    property string copiedValue: ""

    readonly property var adapter: Bluez.Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property int adapterState: adapter ? adapter.state : Bluez.BluetoothAdapterState.Disabled
    readonly property bool blocked: adapterState === Bluez.BluetoothAdapterState.Blocked
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property bool discoverable: adapter?.discoverable ?? false

    readonly property var devices: {
        void root.sortRevision
        if (!adapter || !adapter.devices || !enabled)
            return []

        const list = []
        for (const dev of adapter.devices.values) {
            if (!dev)
                continue
            const isSaved = dev.paired || dev.bonded || dev.connected || dev.pairing
            const display = displayName(dev)
            if (!isSaved && (!display || looksLikeMac(display)))
                continue
            list.push(dev)
        }

        list.sort((a, b) => {
            const rankDiff = deviceRank(b) - deviceRank(a)
            if (rankDiff !== 0)
                return rankDiff
            return displayName(a).localeCompare(displayName(b))
        })
        return list
    }

    readonly property var connectedDevices: {
        void root.sortRevision
        if (!adapter || !adapter.devices || !enabled)
            return []
        return adapter.devices.values.filter(d => d && d.connected)
    }

    readonly property int connectedCount: connectedDevices.length

    readonly property bool connecting: {
        void root.sortRevision
        if (!adapter || !adapter.devices || !enabled)
            return false
        return adapter.devices.values.some(d => d && (d.state === Bluez.BluetoothDeviceState.Connecting || d.pairing))
    }

    readonly property string barIcon: enabled ? "" : "󰂲"

    readonly property string activeOutput: {
        const focused = Compositor.focusedOutput
        if (focused && Quickshell.screens.some(s => s.name === focused))
            return focused
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
    }

    function isMenuScreen(screenName) {
        if (root.menuOutput && Quickshell.screens.some(s => s.name === root.menuOutput))
            return screenName === root.menuOutput
        return screenName === root.activeOutput
    }

    function looksLikeMac(str) {
        return /^([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}$/.test((str || "").trim())
    }

    function displayName(dev) {
        if (!dev)
            return ""
        const alias = (dev.name || "").trim()
        const raw = (dev.deviceName || "").trim()
        if (alias && !looksLikeMac(alias))
            return alias
        if (raw && !looksLikeMac(raw))
            return raw
        return alias || raw || (dev.address || "")
    }

    function deviceRank(dev) {
        if (!dev)
            return 0
        if (dev.connected)
            return 4
        if (dev.state === Bluez.BluetoothDeviceState.Connecting || dev.pairing)
            return 3
        if (dev.paired || dev.bonded)
            return 2
        return 1
    }

    function deviceIcon(dev) {
        const ic = (dev?.icon || "").toLowerCase()
        if (ic.includes("headphone") || ic.includes("headset"))
            return "󰋋"
        if (ic.includes("audio") || ic.includes("speaker"))
            return "󰓃"
        if (ic.includes("keyboard"))
            return "󰌌"
        if (ic.includes("mouse"))
            return "󰍽"
        if (ic.includes("gaming") || ic.includes("joystick"))
            return "󰊗"
        if (ic.includes("phone"))
            return "󰏲"
        if (ic.includes("computer"))
            return "󰌢"
        if (ic.includes("camera"))
            return "󰄀"
        if (ic.includes("printer"))
            return "󰐪"
        if (ic.includes("network"))
            return "󰖩"
        if (ic.includes("multimedia"))
            return "󰎈"
        return ""
    }

    function deviceTypeLabel(dev) {
        const ic = (dev?.icon || "").toLowerCase()
        if (ic.includes("headset"))
            return "Headset"
        if (ic.includes("headphone"))
            return "Headphones"
        if (ic.includes("audio") || ic.includes("speaker"))
            return "Audio"
        if (ic.includes("keyboard"))
            return "Keyboard"
        if (ic.includes("mouse"))
            return "Mouse"
        if (ic.includes("gaming") || ic.includes("joystick"))
            return "Controller"
        if (ic.includes("phone"))
            return "Phone"
        if (ic.includes("computer"))
            return "Computer"
        if (ic.includes("camera"))
            return "Camera"
        if (ic.includes("printer"))
            return "Printer"
        if (ic.includes("network"))
            return "Network"
        return ""
    }

    function openMenu(outputName) {
        root.menuOutput = outputName || ""
        root.menuOpen = true
        root.sortRevision += 1
        Notifications.closeCenter()
        Network.closeMenu()
        Audio.closeMenu()
    }

    function closeMenu() {
        root.menuOpen = false
        root.menuOutput = ""
        root.pendingConnectAddress = ""
        stopScan()
    }

    function toggleMenu(outputName) {
        if (root.menuOpen) {
            if (outputName && !isMenuScreen(outputName)) {
                openMenu(outputName)
            } else {
                closeMenu()
            }
        } else {
            openMenu(outputName)
        }
    }

    function togglePower() {
        if (!root.adapter || root.blocked)
            return
        if (root.adapter.enabled) {
            stopScan()
            root.adapter.discoverable = false
        }
        root.adapter.enabled = !root.adapter.enabled
    }

    function startScan() {
        if (!root.adapter || !root.enabled)
            return
        root.adapter.discovering = true
        scanTimeoutTimer.restart()
    }

    function stopScan() {
        scanTimeoutTimer.stop()
        if (root.adapter && root.adapter.discovering) {
            root.adapter.discovering = false
        }
    }

    function toggleScan() {
        if (!root.adapter || !root.enabled)
            return
        if (root.adapter.discovering)
            stopScan()
        else
            startScan()
    }

    function toggleDiscoverable() {
        if (!root.adapter || !root.enabled)
            return
        root.adapter.discoverable = !root.adapter.discoverable
    }

    function activateDevice(dev) {
        if (!dev)
            return
        if (dev.connected) {
            dev.disconnect()
            return
        }
        if (dev.state === Bluez.BluetoothDeviceState.Connecting || dev.state === Bluez.BluetoothDeviceState.Disconnecting) {
            return
        }
        if (dev.pairing) {
            dev.cancelPair()
            if (root.pendingConnectAddress === dev.address)
                root.pendingConnectAddress = ""
            return
        }
        if (dev.paired || dev.bonded) {
            dev.connect()
        } else {
            root.pendingConnectAddress = dev.address
            dev.pair()
        }
    }

    function toggleTrust(dev) {
        if (!dev)
            return
        dev.trusted = !dev.trusted
    }

    function forgetDevice(dev) {
        if (!dev)
            return
        if (root.pendingConnectAddress === dev.address)
            root.pendingConnectAddress = ""
        dev.forget()
    }

    function copyText(value) {
        if (!value)
            return
        copyProcComponent.createObject(root, {
            command: ["wl-copy", "--", value]
        })
        root.copiedValue = value
        copyResetTimer.restart()
    }

    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() {
            root.sortRevision += 1
        }
    }

    Connections {
        target: root.adapter
        function onEnabledChanged() {
            root.sortRevision += 1
            if (root.adapter && !root.adapter.enabled) {
                scanTimeoutTimer.stop()
            }
        }
        function onDiscoveringChanged() {
            if (root.adapter && !root.adapter.discovering) {
                scanTimeoutTimer.stop()
            }
        }
    }

    Instantiator {
        model: root.adapter ? root.adapter.devices : null

        delegate: Connections {
            required property var modelData
            target: modelData

            function onConnectedChanged() {
                root.sortRevision += 1
            }

            function onStateChanged() {
                root.sortRevision += 1
            }

            function onPairedChanged() {
                root.sortRevision += 1
                if (modelData && modelData.paired && root.pendingConnectAddress === modelData.address) {
                    root.pendingConnectAddress = ""
                    modelData.trusted = true
                    modelData.connect()
                }
            }

            function onBondedChanged() {
                root.sortRevision += 1
            }

            function onPairingChanged() {
                root.sortRevision += 1
                if (modelData && !modelData.pairing && !modelData.paired && root.pendingConnectAddress === modelData.address) {
                    root.pendingConnectAddress = ""
                }
            }

            function onNameChanged() {
                root.sortRevision += 1
            }
        }
    }

    Timer {
        id: scanTimeoutTimer
        interval: 30000
        onTriggered: root.stopScan()
    }

    Timer {
        id: copyResetTimer
        interval: 1500
        onTriggered: root.copiedValue = ""
    }

    Component {
        id: copyProcComponent
        Process {
            running: true
            onExited: destroy()
        }
    }

    IpcHandler {
        target: "bluetooth"

        function toggle(): void { root.toggleMenu() }
        function open(): void { root.openMenu() }
        function close(): void { root.closeMenu() }
        function togglePower(): void { root.togglePower() }
        function toggleScan(): void { root.toggleScan() }
        function status(): string {
            return JSON.stringify({
                menuOpen: root.menuOpen,
                available: root.available,
                enabled: root.enabled,
                discovering: root.discovering,
                discoverable: root.discoverable,
                connectedCount: root.connectedCount,
                connectedDevices: root.connectedDevices.map(d => root.displayName(d))
            })
        }
    }

    Component.onDestruction: {
        stopScan()
    }
}
