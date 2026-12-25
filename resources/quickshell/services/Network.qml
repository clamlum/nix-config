pragma Singleton
import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    readonly property bool menuOpen: ShellUtils.activeMenu === "network"

    property bool rescanning: false
    property string promptingSsid: ""
    property string errorMessage: ""
    property string errorSsid: ""
    property bool hiddenFormOpen: false
    property bool hiddenConnecting: false
    property int sortRevision: 0
    property bool _revisionQueued: false

    // Map of device interface name -> { ip, gateway, connection }
    property var deviceInfo: ({})

    // Optional VPN support (WireGuard wg-quick-wg0 + NetworkManager VPN/wireguard profiles)
    property bool wgAvailable: false
    property bool wgActive: false
    property bool wgBusy: false
    property var nmVpns: []
    property var busyVpns: ({})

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
            root.clearError()
            syncScannerState()
            refreshDetails()
            if (root.wifiAvailable && root.wifiEnabled && root.wifiHardwareEnabled) {
                rescanWifi()
            }
        } else {
            root.promptingSsid = ""
            root.hiddenFormOpen = false
            root.clearError()
            syncScannerState()
        }
    }

    readonly property var allDevices: Networking.devices.values
    readonly property var wiredDevices: allDevices.filter(d => d && d.type === DeviceType.Wired)
    readonly property var wifiDevices: allDevices.filter(d => d && d.type === DeviceType.Wifi)

    readonly property var ethernetDevice: {
        const connected = wiredDevices.find(d => d.connected)
        if (connected)
            return connected
        const linked = wiredDevices.find(d => d.hasLink)
        if (linked)
            return linked
        return wiredDevices.length > 0 ? wiredDevices[0] : null
    }

    readonly property var wifiDevice: {
        const connected = wifiDevices.find(d => d.connected)
        if (connected)
            return connected
        return wifiDevices.length > 0 ? wifiDevices[0] : null
    }

    readonly property bool ethernetAvailable: ethernetDevice !== null
    readonly property bool ethernetConnected: ethernetDevice?.connected ?? false
    readonly property bool ethernetHasLink: ethernetDevice?.hasLink ?? false
    readonly property int ethernetSpeed: ethernetDevice?.linkSpeed ?? 0

    readonly property bool wifiAvailable: wifiDevice !== null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled
    readonly property bool wifiConnected: wifiDevice?.connected ?? false
    readonly property bool wifiConnecting: wifiDevice ? wifiDevice.state === ConnectionState.Connecting : false

    readonly property var activeWifiNetwork: {
        void root.sortRevision
        if (!wifiDevice || !wifiDevice.networks)
            return null
        return wifiDevice.networks.values.find(n => n && n.connected) ?? null
    }

    readonly property int wifiStrength: activeWifiNetwork
        ? Math.round(activeWifiNetwork.signalStrength * 100)
        : 0

    readonly property bool connected: ethernetConnected || wifiConnected
    readonly property int connectivity: Networking.connectivity

    readonly property string connectivityBadge: {
        if (connectivity === NetworkConnectivity.Portal)
            return "Portal"
        if (connectivity === NetworkConnectivity.Limited)
            return "Limited"
        if (connectivity === NetworkConnectivity.None && connected)
            return "No Internet"
        return ""
    }

    readonly property string barIcon: {
        if (ethernetConnected)
            return ""
        if (wifiConnected)
            return signalIcon(wifiStrength, false)
        if (wifiConnecting)
            return "󰤩"
        return "󰌙"
    }

    // Only deduplicate & sort the full Wi-Fi list while the menu is open
    readonly property var wifiNetworks: {
        void root.sortRevision
        if (!root.menuOpen || !wifiDevice || !wifiDevice.networks || !wifiEnabled)
            return []

        const bySsid = new Map()
        for (const net of wifiDevice.networks.values) {
            if (!net || !net.name || net.name.trim() === "")
                continue
            const prev = bySsid.get(net.name)
            if (!prev) {
                bySsid.set(net.name, net)
                continue
            }
            const prevRank = networkRank(prev)
            const nextRank = networkRank(net)
            if (nextRank > prevRank || (nextRank === prevRank && net.signalStrength > prev.signalStrength)) {
                bySsid.set(net.name, net)
            }
        }

        const list = Array.from(bySsid.values())
        list.sort((a, b) => {
            const rankDiff = networkRank(b) - networkRank(a)
            if (rankDiff !== 0)
                return rankDiff
            const sigDiff = (b.signalStrength || 0) - (a.signalStrength || 0)
            if (Math.abs(sigDiff) > 0.001)
                return sigDiff
            return (a.name || "").localeCompare(b.name || "")
        })
        return list
    }

    readonly property bool hasVpns: wgAvailable || nmVpns.length > 0

    function networkRank(net) {
        if (!net)
            return 0
        if (net.connected)
            return 4
        if (net.state === ConnectionState.Connecting)
            return 3
        if (net.known)
            return 2
        return 1
    }

    function isMenuScreen(screenName) {
        return ShellUtils.isMenuScreen("network", screenName)
    }

    function isOpenSecurity(sec) {
        return sec === WifiSecurityType.Open || sec === WifiSecurityType.Owe
    }

    function isEnterpriseSecurity(sec) {
        return sec === WifiSecurityType.Wpa2Eap
            || sec === WifiSecurityType.WpaEap
            || sec === WifiSecurityType.Wpa3SuiteB192
            || sec === WifiSecurityType.DynamicWep
            || sec === WifiSecurityType.Leap
    }

    function securityLabel(sec) {
        switch (sec) {
        case WifiSecurityType.Open:
            return "Open"
        case WifiSecurityType.Owe:
            return "OWE"
        case WifiSecurityType.Sae:
            return "WPA3"
        case WifiSecurityType.Wpa3SuiteB192:
            return "WPA3-EAP"
        case WifiSecurityType.Wpa2Psk:
            return "WPA2"
        case WifiSecurityType.Wpa2Eap:
            return "WPA2-EAP"
        case WifiSecurityType.WpaPsk:
            return "WPA"
        case WifiSecurityType.WpaEap:
            return "WPA-EAP"
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep:
            return "WEP"
        case WifiSecurityType.Leap:
            return "LEAP"
        default:
            return ""
        }
    }

    function signalIcon(strengthPercent, secured) {
        if (secured) {
            if (strengthPercent > 75)
                return "󰤪"
            if (strengthPercent > 50)
                return "󰤧"
            if (strengthPercent > 25)
                return "󰤤"
            return "󰤡"
        }
        if (strengthPercent > 75)
            return "󰤨"
        if (strengthPercent > 50)
            return "󰤥"
        if (strengthPercent > 25)
            return "󰤢"
        return "󰤟"
    }

    function failReasonText(reason) {
        switch (reason) {
        case ConnectionFailReason.NoSecrets:
            return "Password required or incorrect"
        case ConnectionFailReason.WifiAuthTimeout:
            return "Authentication timed out"
        case ConnectionFailReason.WifiNetworkLost:
            return "Network out of range"
        case ConnectionFailReason.WifiClientDisconnected:
            return "Disconnected during handshake"
        case ConnectionFailReason.WifiClientFailed:
            return "Failed to connect to Wi-Fi"
        default:
            return "Connection failed"
        }
    }

    function ipForDevice(devName) {
        if (!devName)
            return ""
        const info = root.deviceInfo[devName]
        return info?.ip || ""
    }

    function connectionNameForDevice(devName) {
        if (!devName)
            return ""
        const info = root.deviceInfo[devName]
        return info?.connection || ""
    }

    function clearError() {
        root.errorMessage = ""
        root.errorSsid = ""
    }

    function syncScannerState() {
        if (!root.wifiDevice)
            return
        const shouldScan = root.menuOpen && root.wifiEnabled && root.wifiHardwareEnabled
        if (root.wifiDevice.scannerEnabled !== shouldScan) {
            root.wifiDevice.scannerEnabled = shouldScan
        }
    }

    function openMenu(outputName) {
        ShellUtils.openMenu("network", outputName)
    }

    function closeMenu() {
        ShellUtils.closeMenu("network")
    }

    function toggleMenu(outputName) {
        ShellUtils.toggleMenu("network", outputName)
    }

    function toggleWifi() {
        if (!root.wifiAvailable || !root.wifiHardwareEnabled)
            return
        root.clearError()
        root.promptingSsid = ""
        root.hiddenFormOpen = false
        Networking.wifiEnabled = !Networking.wifiEnabled
    }

    function rescanWifi() {
        if (!root.wifiAvailable || !root.wifiEnabled || !root.wifiHardwareEnabled)
            return
        if (rescanProc.running)
            return
        syncScannerState()
        root.rescanning = true
        rescanProc.running = true
    }

    function connectNetwork(net) {
        if (!net)
            return
        root.clearError()
        root.hiddenFormOpen = false

        if (net.connected || net.state === ConnectionState.Connecting)
            return

        if (net.known || isOpenSecurity(net.security)) {
            root.promptingSsid = ""
            net.connect()
            return
        }

        if (isEnterpriseSecurity(net.security)) {
            root.errorSsid = net.name
            root.errorMessage = "Enterprise Wi-Fi requires a NetworkManager profile"
            return
        }

        root.promptingSsid = net.name
    }

    function cancelPasswordPrompt() {
        root.promptingSsid = ""
        root.clearError()
    }

    function connectWithPassword(net, password) {
        if (!net)
            return
        const psk = (password || "").toString()
        if (psk.length === 0) {
            root.errorSsid = net.name
            root.errorMessage = "Enter a password to connect"
            return
        }
        root.clearError()
        root.promptingSsid = ""
        net.connectWithPsk(psk)
    }

    function disconnectNetwork(net) {
        if (!net)
            return
        root.clearError()
        if (root.promptingSsid === net.name)
            root.promptingSsid = ""
        net.disconnect()
    }

    function forgetNetwork(net) {
        if (!net)
            return
        root.clearError()
        if (root.promptingSsid === net.name)
            root.promptingSsid = ""
        net.forget()
    }

    function connectWired(device) {
        const dev = device || root.ethernetDevice
        if (!dev)
            return
        root.clearError()
        if (dev.network) {
            dev.network.connect()
        } else if (dev.name) {
            runOneShot(["nmcli", "device", "connect", dev.name], true)
        }
    }

    function disconnectWired(device) {
        const dev = device || root.ethernetDevice
        if (!dev)
            return
        root.clearError()
        dev.disconnect()
    }

    function toggleHiddenForm() {
        root.hiddenFormOpen = !root.hiddenFormOpen
        if (root.hiddenFormOpen) {
            root.promptingSsid = ""
            root.clearError()
        }
    }

    function connectHiddenNetwork(ssid, password) {
        const cleanSsid = (ssid || "").trim()
        if (!cleanSsid) {
            root.errorSsid = ""
            root.errorMessage = "Enter a network name (SSID)"
            return
        }
        if (root.hiddenConnecting)
            return

        root.clearError()
        root.hiddenConnecting = true

        const ifname = (root.wifiDevice && root.wifiDevice.name) ? root.wifiDevice.name : ""
        const hasPassword = !!(password && password.length > 0)
        const script = hasPassword
            ? [
                "set -euo pipefail",
                "IFS= read -r pw",
                "pwfile=$(mktemp)",
                "trap 'rm -f \"$pwfile\"' EXIT",
                "chmod 600 \"$pwfile\"",
                "printf '802-11-wireless-security.psk:%s\\n' \"$pw\" > \"$pwfile\"",
                "ssid=\"$1\"; ifname=\"$2\"",
                "nmcli connection delete id \"$ssid\" >/dev/null 2>&1 || true",
                "add_args=(connection add type wifi con-name \"$ssid\" ssid \"$ssid\" wifi.hidden yes wifi-sec.key-mgmt wpa-psk)",
                "[ -n \"$ifname\" ] && add_args+=(ifname \"$ifname\")",
                "nmcli \"${add_args[@]}\" >/dev/null",
                "nmcli connection up id \"$ssid\" passwd-file \"$pwfile\""
              ].join("; ")
            : [
                "set -euo pipefail",
                "ssid=\"$1\"; ifname=\"$2\"",
                "args=(device wifi connect \"$ssid\" hidden yes)",
                "[ -n \"$ifname\" ] && args+=(ifname \"$ifname\")",
                "nmcli \"${args[@]}\""
              ].join("; ")

        const proc = hiddenProcComponent.createObject(root, {
            command: ["bash", "-c", script, "--", cleanSsid, ifname],
            stdinEnabled: hasPassword,
            secretPayload: hasPassword ? (password + "\n") : ""
        })
        if (hasPassword && proc) {
            proc.write(proc.secretPayload)
            proc.stdinEnabled = false
        }
    }

    function toggleWireguard() {
        if (!root.wgAvailable || root.wgBusy)
            return
        root.clearError()
        root.wgBusy = true
        const action = root.wgActive ? "stop" : "start"
        wgToggleComponent.createObject(root, {
            command: ["sudo", "-n", "/run/current-system/sw/bin/systemctl", action, "wg-quick-wg0"]
        })
    }

    function toggleNmVpn(name, currentlyActive) {
        if (!name || root.busyVpns[name])
            return
        root.clearError()
        const nextBusy = Object.assign({}, root.busyVpns)
        nextBusy[name] = true
        root.busyVpns = nextBusy
        const action = currentlyActive ? "down" : "up"
        nmVpnToggleComponent.createObject(root, {
            vpnName: name,
            command: ["nmcli", "connection", action, name]
        })
    }

    function refreshDetails() {
        if (!deviceInfoProc.running)
            deviceInfoProc.running = true
        if (!nmVpnProc.running)
            nmVpnProc.running = true
        if (root.wgAvailable && !wgStatusProc.running)
            wgStatusProc.running = true
    }

    function parseDeviceShow(rawText) {
        const info = {}
        let currentDev = ""
        const lines = (rawText || "").split(/\r?\n/)
        for (const line of lines) {
            if (!line) {
                currentDev = ""
                continue
            }
            const sep = line.indexOf(":")
            if (sep < 0)
                continue
            const key = line.slice(0, sep)
            const val = line.slice(sep + 1).replace(/\\:/g, ":").trim()
            if (key === "GENERAL.DEVICE") {
                currentDev = val
                if (currentDev && !info[currentDev]) {
                    info[currentDev] = { ip: "", gateway: "", connection: "" }
                }
            } else if (currentDev && info[currentDev]) {
                if (key === "GENERAL.CONNECTION" && val !== "--") {
                    info[currentDev].connection = val
                } else if (key.startsWith("IP4.ADDRESS") && !info[currentDev].ip && val) {
                    const slash = val.indexOf("/")
                    info[currentDev].ip = slash > 0 ? val.slice(0, slash) : val
                } else if (key === "IP4.GATEWAY" && val && val !== "--") {
                    info[currentDev].gateway = val
                }
            }
        }
        root.deviceInfo = info
    }

    function parseNmVpns(rawText) {
        const list = []
        const lines = (rawText || "").split(/\r?\n/)
        for (const line of lines) {
            if (!line)
                continue
            const parts = []
            let cur = ""
            for (let i = 0; i < line.length; i++) {
                if (line[i] === "\\" && i + 1 < line.length) {
                    cur += line[i + 1]
                    i++
                } else if (line[i] === ":") {
                    parts.push(cur)
                    cur = ""
                } else {
                    cur += line[i]
                }
            }
            parts.push(cur)
            if (parts.length < 4)
                continue
            const name = parts[0]
            const type = parts[1]
            const active = parts[2] === "yes"
            const device = parts[3]
            if (type === "vpn" || type === "wireguard") {
                list.push({
                    name: name,
                    type: type,
                    active: active,
                    device: device
                })
            }
        }
        list.sort((a, b) => {
            if (a.active !== b.active)
                return a.active ? -1 : 1
            return a.name.localeCompare(b.name)
        })
        root.nmVpns = list
    }

    function runOneShot(cmd, refreshAfter) {
        oneShotProcComponent.createObject(root, {
            command: cmd,
            refreshAfter: !!refreshAfter
        })
    }

    Connections {
        target: root.wifiDevice ? root.wifiDevice.networks : null
        function onValuesChanged() {
            root._bumpRevision()
        }
    }

    Connections {
        target: root.wifiDevice
        function onConnectedChanged() {
            root._bumpRevision()
            if (root.menuOpen)
                root.refreshDetails()
        }
        function onStateChanged() {
            root._bumpRevision()
            if (root.menuOpen)
                root.refreshDetails()
        }
    }

    Connections {
        target: root.ethernetDevice
        function onConnectedChanged() {
            if (root.menuOpen)
                root.refreshDetails()
        }
        function onStateChanged() {
            if (root.menuOpen)
                root.refreshDetails()
        }
    }

    Connections {
        target: Networking
        function onWifiEnabledChanged() {
            root.syncScannerState()
            root._bumpRevision()
            if (root.menuOpen && Networking.wifiEnabled) {
                root.rescanWifi()
            }
        }
    }

    Instantiator {
        model: root.wifiDevice ? root.wifiDevice.networks : null

        delegate: Connections {
            required property var modelData
            target: modelData

            function onConnectedChanged() {
                root._bumpRevision()
                if (modelData && modelData.connected) {
                    if (root.promptingSsid === modelData.name)
                        root.promptingSsid = ""
                    if (root.errorSsid === modelData.name)
                        root.clearError()
                    if (root.menuOpen)
                        root.refreshDetails()
                }
            }

            function onStateChanged() {
                if (root.menuOpen || (modelData && modelData.connected))
                    root._bumpRevision()
            }

            function onKnownChanged() {
                if (root.menuOpen)
                    root._bumpRevision()
            }

            function onConnectionFailed(reason) {
                if (!modelData)
                    return
                root.errorSsid = modelData.name
                root.errorMessage = root.failReasonText(reason)
                if (reason === ConnectionFailReason.NoSecrets || reason === ConnectionFailReason.WifiAuthTimeout) {
                    if (!root.isOpenSecurity(modelData.security) && !root.isEnterpriseSecurity(modelData.security)) {
                        root.promptingSsid = modelData.name
                    }
                }
            }
        }
    }

    Timer {
        id: detailPollTimer
        interval: 4000
        repeat: true
        running: root.menuOpen
        onTriggered: root.refreshDetails()
    }

    Process {
        id: rescanProc
        command: ["nmcli", "device", "wifi", "rescan"]
        onExited: {
            root.rescanning = false
            root._bumpRevision()
        }
    }

    Process {
        id: deviceInfoProc
        command: ["nmcli", "-t", "-f", "GENERAL.DEVICE,GENERAL.CONNECTION,IP4.ADDRESS,IP4.GATEWAY", "device", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.parseDeviceShow(text)
        }
    }

    Process {
        id: nmVpnProc
        command: ["nmcli", "-t", "-f", "NAME,TYPE,ACTIVE,DEVICE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: root.parseNmVpns(text)
        }
    }

    Process {
        id: wgDetectProc
        command: ["systemctl", "list-unit-files", "wg-quick-wg0.service", "--no-legend"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.wgAvailable = text.indexOf("wg-quick-wg0.service") !== -1
                if (root.wgAvailable && !wgStatusProc.running)
                    wgStatusProc.running = true
            }
        }
    }

    Process {
        id: wgStatusProc
        command: ["systemctl", "is-active", "--quiet", "wg-quick-wg0"]
        onExited: code => {
            root.wgActive = (code === 0)
        }
    }

    Component {
        id: wgToggleComponent
        Process {
            running: true
            stderr: StdioCollector {
                id: wgErr
            }
            onExited: code => {
                root.wgBusy = false
                if (code !== 0) {
                    const msg = wgErr.text.trim()
                    root.errorSsid = ""
                    root.errorMessage = msg || "Failed to toggle WireGuard VPN"
                }
                if (!wgStatusProc.running)
                    wgStatusProc.running = true
                destroy()
            }
        }
    }

    Component {
        id: nmVpnToggleComponent
        Process {
            property string vpnName: ""
            running: true
            stderr: StdioCollector {
                id: vpnErr
            }
            onExited: code => {
                const nextBusy = Object.assign({}, root.busyVpns)
                delete nextBusy[vpnName]
                root.busyVpns = nextBusy
                if (code !== 0) {
                    const msg = vpnErr.text.trim().replace(/^Error:\s*/i, "")
                    root.errorSsid = ""
                    root.errorMessage = msg || `Failed to toggle ${vpnName}`
                }
                root.refreshDetails()
                destroy()
            }
        }
    }

    Component {
        id: hiddenProcComponent
        Process {
            property string secretPayload: ""
            running: true
            stderr: StdioCollector {
                id: hiddenErr
            }
            onExited: code => {
                root.hiddenConnecting = false
                if (code === 0) {
                    root.hiddenFormOpen = false
                    root.clearError()
                    root.refreshDetails()
                } else {
                    const msg = hiddenErr.text.trim().replace(/^Error:\s*/i, "")
                    root.errorSsid = ""
                    root.errorMessage = msg || "Failed to connect to hidden network"
                }
                destroy()
            }
        }
    }

    Component {
        id: oneShotProcComponent
        Process {
            property bool refreshAfter: false
            running: true
            stderr: StdioCollector {
                id: oneShotErr
            }
            onExited: code => {
                if (code !== 0) {
                    const msg = oneShotErr.text.trim().replace(/^Error:\s*/i, "")
                    if (msg) {
                        root.errorSsid = ""
                        root.errorMessage = msg
                    }
                }
                if (refreshAfter)
                    root.refreshDetails()
                destroy()
            }
        }
    }

    IpcHandler {
        target: "network"

        function toggle(): void { root.toggleMenu() }
        function open(): void { root.openMenu() }
        function close(): void { root.closeMenu() }
        function toggleWifi(): void { root.toggleWifi() }
        function rescan(): void { root.rescanWifi() }
        function status(): string {
            return JSON.stringify({
                menuOpen: root.menuOpen,
                connected: root.connected,
                ethernetConnected: root.ethernetConnected,
                wifiEnabled: root.wifiEnabled,
                wifiConnected: root.wifiConnected,
                wifiSsid: root.activeWifiNetwork?.name ?? "",
                wifiStrength: root.wifiStrength,
                connectivity: NetworkConnectivity.toString(root.connectivity)
            })
        }
    }

    Component.onDestruction: {
        if (root.wifiDevice)
            root.wifiDevice.scannerEnabled = false
    }
}
