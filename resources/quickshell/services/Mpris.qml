pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

Singleton {
    id: root

    property var playerOrder: []
    property bool refreshPending: false
    property string autoShiftDirection: "shift"
    property int autoShiftAttempts: 0

    readonly property var playerList: (Mpris.players ? Mpris.players.values : [])
        .filter(p => p && p.dbusName !== "org.mpris.MediaPlayer2.playerctld")

    onPlayerListChanged: scheduleRefresh()
    onPlayerOrderChanged: scheduleAutoShift()
    onPlayerChanged: scheduleAutoShift()
    onActiveChanged: scheduleAutoShift()

    readonly property var player: {
        const list = playerList
        if (!list || list.length === 0)
            return null
        for (const busName of playerOrder) {
            const p = list.find(pl => pl?.dbusName === busName)
            if (p)
                return p
        }
        return list.find(pl => pl?.isPlaying === true) || list[0] || null
    }

    readonly property string title: (player?.trackTitle || "").toString()
    readonly property string artist: (player?.trackArtist || "").toString()
    readonly property string album: (player?.trackAlbum || "").toString()
    readonly property bool active: !!player && player.playbackState !== MprisPlaybackState.Stopped
    readonly property string identity: (player?.identity || "").toString()
    readonly property string icon: {
        const id = identity.toLowerCase()
        if (id.includes("helium"))
            return ""
        if (player !== null)
            return ""
        return ""
    }
    readonly property string artUrl: player?.trackArtUrl || ""

    function scheduleRefresh() {
        debounce.restart()
    }

    function refreshNow() {
        if (orderProc.running) {
            root.refreshPending = true
            return
        }
        root.refreshPending = false
        orderProc.running = true
    }

    function applyOrder(text) {
        const trimmed = (text || "").trim()
        if (!trimmed)
            return
        try {
            const parsed = JSON.parse(trimmed)
            if (Array.isArray(parsed.data))
                root.playerOrder = parsed.data
        } catch (e) {
            // Ignore transient parse failures
        }
    }

    function isPlayerActive(p) {
        return !!p && p.playbackState !== MprisPlaybackState.Stopped
    }

    function hasActiveOtherPlayer(currentBusName) {
        for (const busName of root.playerOrder) {
            if (busName === currentBusName)
                continue
            const other = root.playerList.find(pl => pl?.dbusName === busName)
            if (isPlayerActive(other))
                return true
        }
        return false
    }

    function scheduleAutoShift() {
        const current = root.player
        if (!current || isPlayerActive(current)) {
            autoShiftTimer.stop()
            root.autoShiftAttempts = 0
            root.autoShiftDirection = "shift"
            return
        }
        if (root.playerOrder.length <= 1 || !hasActiveOtherPlayer(current.dbusName)) {
            autoShiftTimer.stop()
            return
        }
        autoShiftTimer.restart()
    }

    function performAutoShift() {
        if (orderProc.running || shiftProc.running || debounce.running) {
            autoShiftTimer.restart()
            return
        }
        const current = root.player
        if (!current || isPlayerActive(current)) {
            root.autoShiftAttempts = 0
            root.autoShiftDirection = "shift"
            return
        }
        if (root.playerOrder.length <= 1 || root.autoShiftAttempts >= root.playerOrder.length)
            return
        if (!hasActiveOtherPlayer(current.dbusName))
            return

        root.autoShiftAttempts += 1
        runShift(root.autoShiftDirection)
    }

    function shift() {
        autoShiftTimer.stop()
        root.autoShiftDirection = "shift"
        root.autoShiftAttempts = 0
        runShift("shift")
    }

    function unshift() {
        autoShiftTimer.stop()
        root.autoShiftDirection = "unshift"
        root.autoShiftAttempts = 0
        runShift("unshift")
    }

    function runShift(cmd) {
        if (shiftProc.running)
            return
        shiftProc.command = ["playerctld", cmd]
        shiftProc.running = true
    }

    function playPause() {
        if (!player || !player.canControl)
            return
        if (player.isPlaying === true) {
            if (player.canPause || player.canTogglePlaying)
                player.pause()
        } else {
            if (player.canPlay || player.canTogglePlaying)
                player.play()
        }
    }

    function previous() {
        if (player && player.canControl && player.canGoPrevious)
            player.previous()
    }

    function next() {
        if (player && player.canControl && player.canGoNext)
            player.next()
    }

    function wheelVolume(up) {
        if (!player || !player.canControl || !player.volumeSupported)
            return
        if (up)
            player.volume = Math.min(1.0, player.volume + 0.05)
        else
            player.volume = Math.max(0.0, player.volume - 0.05)
    }

    Process {
        id: orderProc
        command: [
            "busctl", "--user", "-j", "get-property",
            "org.mpris.MediaPlayer2.playerctld",
            "/org/mpris/MediaPlayer2",
            "com.github.altdesktop.playerctld",
            "PlayerNames"
        ]
        stdout: StdioCollector {
            onStreamFinished: root.applyOrder(text)
        }
        onRunningChanged: {
            if (!running && root.refreshPending)
                root.refreshNow()
        }
    }

    Process {
        id: shiftProc
        onRunningChanged: {
            if (!running)
                root.scheduleRefresh()
        }
    }

    Process {
        id: watchProc
        command: [
            "dbus-monitor", "--session", "--monitor",
            "type='signal',interface='com.github.altdesktop.playerctld'",
            "type='signal',interface='org.freedesktop.DBus.Properties',path='/org/mpris/MediaPlayer2',arg0='com.github.altdesktop.playerctld'"
        ]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("signal "))
                    root.scheduleRefresh()
            }
        }
        onRunningChanged: {
            if (!running)
                restartTimer.start()
        }
    }

    Timer {
        id: debounce
        interval: 40
        onTriggered: root.refreshNow()
    }

    Timer {
        id: autoShiftTimer
        interval: 250
        onTriggered: root.performAutoShift()
    }

    Timer {
        id: restartTimer
        interval: 1000
        onTriggered: {
            if (!watchProc.running)
                watchProc.running = true
        }
    }

    Component.onCompleted: refreshNow()
}
