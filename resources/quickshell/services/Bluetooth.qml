pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth as Bluez

Singleton {
    id: root

    readonly property bool menuOpen: ShellUtils.activeMenu === "bluetooth"
    property int sortRevision: 0
    property bool _revisionQueued: false
    property string pendingConnectAddress: ""

    readonly property var adapter: Bluez.Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property int adapterState: adapter ? adapter.state : Bluez.BluetoothAdapterState.Disabled
    readonly property bool blocked: adapterState === Bluez.BluetoothAdapterState.Blocked
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property bool discoverable: adapter?.discoverable ?? false

    function _bumpRevision() {
        if (root._revisionQueued)
            return
        root._revisionQueued = true
        Qt.callLater(() => {
            root._revisionQueued = false
            root.sortRevision += 1
        })
    }

    onMenuOpenChanged: {
        if (menuOpen) {
            root._bumpRevision()
        } else {
            root.pendingConnectAddress = ""
            stopScan()
        }
    }

    // Only build & sort full device list while menu is open
    readonly property var devices: {
        void root.sortRevision
        if (!root.menuOpen || !adapter || !adapter.devices || !enabled)
            return []

        const keyed = []
        for (const dev of adapter.devices.values) {
            if (!dev)
                continue
            const isSaved = dev.paired || dev.bonded || dev.connected || dev.pairing
            const display = displayName(dev)
            if (!isSaved && (!display || looksLikeMac(display)))
                continue
            keyed.push({ dev: dev, rank: deviceRank(dev), name: display })
        }

        keyed.sort((a, b) => {
            if (b.rank !== a.rank)
                return b.rank - a.rank
            return a.name.localeCompare(b.name)
        })
        return keyed.map(x => x.dev)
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

    function isMenuScreen(screenName) {
        return ShellUtils.isMenuScreen("bluetooth", screenName)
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
        ShellUtils.openMenu("bluetooth", outputName)
    }

    function closeMenu() {
        ShellUtils.closeMenu("bluetooth")
    }

    function toggleMenu(outputName) {
        ShellUtils.toggleMenu("bluetooth", outputName)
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

    Connections {
        target: root.adapter ? root.adapter.devices : null
        function onValuesChanged() {
            root._bumpRevision()
        }
    }

    Connections {
        target: root.adapter
        function onEnabledChanged() {
            root._bumpRevision()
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
                root._bumpRevision()
            }

            function onStateChanged() {
                root._bumpRevision()
            }

            function onPairedChanged() {
                root._bumpRevision()
                if (modelData && modelData.paired && root.pendingConnectAddress === modelData.address) {
                    root.pendingConnectAddress = ""
                    modelData.trusted = true
                    modelData.connect()
                }
            }

            function onBondedChanged() {
                root._bumpRevision()
            }

            function onPairingChanged() {
                root._bumpRevision()
                if (modelData && !modelData.pairing && !modelData.paired && root.pendingConnectAddress === modelData.address) {
                    root.pendingConnectAddress = ""
                }
            }

            function onNameChanged() {
                if (root.menuOpen)
                    root._bumpRevision()
            }
        }
    }

    Timer {
        id: scanTimeoutTimer
        interval: 30000
        onTriggered: root.stopScan()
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
