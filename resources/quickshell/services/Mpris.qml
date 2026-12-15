pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

Singleton {
    id: root

    property var playerOrder: []
    property bool refreshPending: false

    readonly property var playerList: (Mpris.players ? Mpris.players.values : [])
        .filter(p => p && p.dbusName !== "org.mpris.MediaPlayer2.playerctld")

    onPlayerListChanged: scheduleRefresh()

    readonly property var player: {
        const list = playerList;
        if (!list || list.length === 0)
            return null;
        for (const busName of playerOrder) {
            const p = list.find(pl => pl?.dbusName === busName);
            if (p) return p;
        }
        return list.find(pl => pl?.isPlaying === true) || list[0] || null;
    }

    readonly property string title: (player?.trackTitle || "").toString()
    readonly property string artist: (player?.trackArtist || "").toString()
    readonly property string album: (player?.trackAlbum || "").toString()
    readonly property bool active: !!player && player.playbackState !== MprisPlaybackState.Stopped
    readonly property string identity: (player?.identity || "").toString()
    readonly property string icon: {
        const id = identity.toLowerCase();
        if (id.includes("spotify"))
            return "";
        else if (id.includes("helium"))
            return "";
        else if (player !== null)
            return "";
        return "";
    }
    readonly property string artUrl: player?.trackArtUrl || ""

    function scheduleRefresh() {
        debounce.restart();
    }

    function refreshNow() {
        if (orderProc.running) {
            root.refreshPending = true;
            return;
        }
        root.refreshPending = false;
        orderProc.running = true;
    }

    function applyOrder(text) {
        const trimmed = (text || "").trim();
        if (!trimmed)
            return;
        try {
            const parsed = JSON.parse(trimmed);
            if (Array.isArray(parsed.data))
                root.playerOrder = parsed.data;
        } catch (e) {
            // Ignore transient parse failures
        }
    }

    function shift() {
        runShift("shift");
    }

    function unshift() {
        runShift("unshift");
    }

    function runShift(cmd) {
        if (shiftProc.running)
            return;
        shiftProc.command = ["playerctld", cmd];
        shiftProc.running = true;
    }

    function playPause() {
        if (!player) return;
        if (player.isPlaying === true) player.pause();
        else player.play();
    }
    function previous() { if (player) player.previous(); }
    function next() { if (player) player.next(); }
    function wheelVolume(up) {
        if (!player) return;
        if (up) player.volume = Math.min(1.0, player.volume + 0.05);
        else player.volume = Math.max(0.0, player.volume - 0.05);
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
                root.refreshNow();
        }
    }

    Process {
        id: shiftProc
        onRunningChanged: {
            if (!running)
                root.scheduleRefresh();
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
                    root.scheduleRefresh();
            }
        }
        onRunningChanged: {
            if (!running)
                restartTimer.start();
        }
    }

    Timer {
        id: debounce
        interval: 40
        onTriggered: root.refreshNow()
    }

    Timer {
        id: restartTimer
        interval: 1000
        onTriggered: {
            if (!watchProc.running)
                watchProc.running = true;
        }
    }

    Component.onCompleted: refreshNow()
}
