pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root

    property bool menuOpen: false
    property string menuOutput: ""
    property string activeTab: "clients" // "clients" | "outputs" | "inputs"

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource

    readonly property var trackedAudioNodes: {
        const list = []
        if (defaultSink)
            list.push(defaultSink)
        if (defaultSource)
            list.push(defaultSource)
        if (menuOpen) {
            for (const n of Pipewire.nodes.values) {
                if (n && n.audio && !list.includes(n))
                    list.push(n)
            }
        }
        return list
    }

    PwObjectTracker {
        objects: root.trackedAudioNodes
    }

    readonly property var outputs: {
        const list = []
        for (const n of Pipewire.nodes.values) {
            if (!n || !n.audio || n.isStream || !n.isSink)
                continue
            if (isVirtualFilterNode(n) && n !== root.defaultSink)
                continue
            list.push(n)
        }
        list.sort((a, b) => {
            const aDef = a === root.defaultSink ? 1 : 0
            const bDef = b === root.defaultSink ? 1 : 0
            if (aDef !== bDef)
                return bDef - aDef
            const nameDiff = nodeTitle(a).localeCompare(nodeTitle(b))
            if (nameDiff !== 0)
                return nameDiff
            return a.id - b.id
        })
        return list
    }

    readonly property var inputs: {
        const list = []
        for (const n of Pipewire.nodes.values) {
            if (!n || !n.audio || n.isStream || n.isSink)
                continue
            if (isVirtualFilterNode(n) && n !== root.defaultSource)
                continue
            list.push(n)
        }
        list.sort((a, b) => {
            const aDef = a === root.defaultSource ? 1 : 0
            const bDef = b === root.defaultSource ? 1 : 0
            if (aDef !== bDef)
                return bDef - aDef
            const nameDiff = nodeTitle(a).localeCompare(nodeTitle(b))
            if (nameDiff !== 0)
                return nameDiff
            return a.id - b.id
        })
        return list
    }

    readonly property var clients: {
        const list = []
        for (const n of Pipewire.nodes.values) {
            if (!n || !n.audio || !n.isStream)
                continue
            list.push(n)
        }
        list.sort((a, b) => {
            // Playback streams before recording streams
            if (a.isSink !== b.isSink)
                return a.isSink ? -1 : 1
            const nameDiff = nodeTitle(a).localeCompare(nodeTitle(b))
            if (nameDiff !== 0)
                return nameDiff
            return a.id - b.id
        })
        return list
    }

    readonly property int sinkLevel: defaultSink?.audio ? Math.round(defaultSink.audio.volume * 100) : 0
    readonly property bool sinkMuted: defaultSink?.audio?.muted ?? false
    readonly property int sourceLevel: defaultSource?.audio ? Math.round(defaultSource.audio.volume * 100) : 0
    readonly property bool sourceMuted: defaultSource?.audio?.muted ?? false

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

    function isVirtualFilterNode(node) {
        if (!node)
            return false
        const name = (node.name || "").toLowerCase()
        if (name === "easyeffects_sink" || name === "easyeffects_source" || name.startsWith("ee_"))
            return true
        const props = node.properties || {}
        if (props["node.link-group"] && (props["node.link-group"].toString().startsWith("ee_")))
            return true
        return false
    }

    function cleanBinaryName(raw) {
        let s = (raw || "").toString().trim()
        if (!s)
            return ""
        if (s.startsWith("."))
            s = s.slice(1)
        if (s.endsWith("-wrapped_"))
            s = s.slice(0, -9)
        else if (s.endsWith("-wrapped"))
            s = s.slice(0, -8)
        return s.trim()
    }

    function resolveIconSource(raw) {
        if (!raw)
            return ""
        const s = raw.toString().trim()
        if (!s)
            return ""
        if (s.startsWith("image://") || s.startsWith("file://") || s.startsWith("qrc://"))
            return s
        if (s.startsWith("/"))
            return "file://" + s
        return Quickshell.iconPath(s, true) || ""
    }

    function lookupDesktopEntry(id) {
        if (!id)
            return null
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) || null
    }

    function extractAlsaWrapperApp(raw) {
        const m = /^PipeWire ALSA \[(.+)\]$/.exec((raw || "").trim())
        return m ? cleanBinaryName(m[1]) : ""
    }

    function nodeTitle(node) {
        if (!node)
            return ""
        const props = node.properties || {}

        if (node.isStream) {
            const rawApp = (props["application.name"] || "").toString().trim()
            const rawBin = cleanBinaryName(props["application.process.binary"] || "")
            const alsaApp = extractAlsaWrapperApp(rawApp)

            const genericApps = ["webrtc voiceengine", "chromium", "alsa plug-in", "playback", "recording", "pipewire"]
            const appIsGeneric = !rawApp || genericApps.includes(rawApp.toLowerCase())

            if (alsaApp) {
                const de = lookupDesktopEntry(alsaApp)
                return (de && de.name) ? de.name : alsaApp
            }

            if (appIsGeneric && rawBin) {
                const de = lookupDesktopEntry(rawBin)
                return (de && de.name) ? de.name : rawBin
            }

            if (rawApp) {
                const de = lookupDesktopEntry(rawApp)
                if (de && de.name)
                    return de.name
                return rawApp
            }

            if (rawBin)
                return rawBin

            return (node.description || node.nickname || node.name || "Audio Stream").toString()
        }

        const nick = (node.nickname || "").toString().trim()
        const desc = (node.description || "").toString().trim()
        if (nick)
            return nick
        if (desc)
            return desc
        return (node.name || "Audio Device").toString()
    }

    function nodeSubtitle(node) {
        if (!node)
            return ""
        const props = node.properties || {}

        if (node.isStream) {
            const title = nodeTitle(node)
            const media = (props["media.name"] || "").toString().trim()
            const rawApp = (props["application.name"] || "").toString().trim()
            const genericMedia = ["playstream", "recstream", "alsa playback", "audio stream", "playback", "input", "output"]

            if (media && !genericMedia.includes(media.toLowerCase()) && media.toLowerCase() !== title.toLowerCase()) {
                return media
            }
            if (rawApp && rawApp.toLowerCase() !== title.toLowerCase() && !rawApp.startsWith("PipeWire ALSA [")) {
                return rawApp
            }
            return node.isSink ? "Playback" : "Recording"
        }

        const nick = (node.nickname || "").toString().trim()
        const desc = (node.description || "").toString().trim()
        if (!desc || desc === nick)
            return ""
        if (nick && desc.startsWith(nick + " "))
            return desc.slice(nick.length + 1).trim()
        return desc
    }

    function clientIconSource(node) {
        if (!node || !node.isStream)
            return ""
        const props = node.properties || {}

        const directIcon = resolveIconSource(props["application.icon-name"] || "")
        if (directIcon)
            return directIcon

        const candidates = [
            cleanBinaryName(props["application.process.binary"] || ""),
            extractAlsaWrapperApp(props["application.name"] || ""),
            (props["application.name"] || "").toString().trim()
        ]
        for (const c of candidates) {
            if (!c)
                continue
            const de = lookupDesktopEntry(c)
            if (de && de.icon) {
                const resolved = resolveIconSource(de.icon)
                if (resolved)
                    return resolved
            }
        }
        return ""
    }

    function nodeGlyph(node) {
        if (!node)
            return ""
        const muted = node.audio?.muted ?? false
        if (node.isStream) {
            if (node.isSink)
                return muted ? "󰖁" : ""
            return muted ? "" : ""
        }
        if (!node.isSink)
            return muted ? "" : ""

        if (muted)
            return "󰖁"
        const hay = `${node.name || ""} ${node.description || ""} ${node.nickname || ""}`.toLowerCase()
        if (hay.includes("headset") || hay.includes("headphone") || hay.includes("blackshark") || hay.includes("earbud") || hay.includes("airpod"))
            return "󰋋"
        if (hay.includes("hdmi") || hay.includes("displayport"))
            return "󰍹"
        if (hay.includes("bluez"))
            return "󰂯"
        return ""
    }

    function setTab(tab) {
        if (tab === "clients" || tab === "outputs" || tab === "inputs") {
            root.activeTab = tab
        }
    }

    function cycleTab(delta) {
        const order = ["clients", "outputs", "inputs"]
        const idx = order.indexOf(root.activeTab)
        const next = ((idx < 0 ? 0 : idx) + delta + order.length) % order.length
        root.activeTab = order[next]
    }

    function openMenu(outputName, tab) {
        Notifications.closeCenter()
        Network.closeMenu()
        Bluetooth.closeMenu()
        if (tab === "clients" || tab === "outputs" || tab === "inputs")
            root.activeTab = tab
        root.menuOutput = outputName || ""
        root.menuOpen = true
    }

    function closeMenu() {
        root.menuOpen = false
        root.menuOutput = ""
    }

    function toggleMenu(outputName, tab) {
        if (root.menuOpen) {
            const sameScreen = !outputName || isMenuScreen(outputName)
            const switchTab = tab && tab !== root.activeTab
            if (!sameScreen || switchTab) {
                openMenu(outputName, tab)
            } else {
                closeMenu()
            }
        } else {
            openMenu(outputName, tab)
        }
    }

    function toggleMute(node) {
        if (!node || !node.audio)
            return
        node.audio.muted = !node.audio.muted
    }

    function setVolume(node, value) {
        if (!node || !node.audio)
            return
        const clamped = Math.max(0, Math.min(1.5, value))
        node.audio.volume = clamped
    }

    function adjustVolume(node, delta) {
        if (!node || !node.audio)
            return
        const maxVol = Math.max(1.0, node.audio.volume)
        const next = Math.max(0, Math.min(maxVol, Math.round((node.audio.volume + delta) * 100) / 100))
        node.audio.volume = next
    }

    function setDefaultOutput(node) {
        if (!node || node.isStream || !node.isSink)
            return
        Pipewire.preferredDefaultAudioSink = node
    }

    function setDefaultInput(node) {
        if (!node || node.isStream || node.isSink)
            return
        Pipewire.preferredDefaultAudioSource = node
    }

    IpcHandler {
        target: "audio"

        function toggle(): void { root.toggleMenu() }
        function open(tab: string): void { root.openMenu("", tab) }
        function close(): void { root.closeMenu() }
        function setTab(tab: string): void { root.setTab(tab) }
        function toggleMute(): void { root.toggleMute(root.defaultSink) }
        function toggleMicMute(): void { root.toggleMute(root.defaultSource) }
        function status(): string {
            return JSON.stringify({
                menuOpen: root.menuOpen,
                activeTab: root.activeTab,
                sink: root.defaultSink ? root.nodeTitle(root.defaultSink) : "",
                sinkLevel: root.sinkLevel,
                sinkMuted: root.sinkMuted,
                source: root.defaultSource ? root.nodeTitle(root.defaultSource) : "",
                sourceLevel: root.sourceLevel,
                sourceMuted: root.sourceMuted,
                clients: root.clients.length,
                outputs: root.outputs.length,
                inputs: root.inputs.length
            })
        }
    }
}
