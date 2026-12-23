pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property bool enabled: !!Quickshell.env("MANGO_INSTANCE_SIGNATURE")

    property var workspaces: []
    property var windows: []
    property int focusedWindowId: -1
    property var focusedWindow: null
    property string focusedOutput: ""

    property bool hideEmptyWorkspaces: true

    // Cached state parsed directly from mmsg watch streams (no polling subprocesses)
    property var _clients: []
    property var _monitorTags: ({})
    property string _activeMonitor: ""
    property bool _rebuildQueued: false
    property string _lastSnapshot: ""

    function _queueRebuild() {
        if (root._rebuildQueued)
            return
        root._rebuildQueued = true
        Qt.callLater(root._rebuildState)
    }

    function _handleClientsLine(line) {
        const s = (line || "").trim()
        if (!s)
            return
        let obj
        try {
            obj = JSON.parse(s)
        } catch (e) {
            return
        }
        if (Array.isArray(obj.clients)) {
            root._clients = obj.clients
            root._queueRebuild()
        }
    }

    function _handleMonitorsLine(line) {
        const s = (line || "").trim()
        if (!s)
            return
        let obj
        try {
            obj = JSON.parse(s)
        } catch (e) {
            return
        }
        if (!Array.isArray(obj.monitors))
            return

        const nextTags = Object.assign({}, root._monitorTags)
        let activeMon = ""
        for (const m of obj.monitors) {
            if (!m || !m.name)
                continue
            if (m.active)
                activeMon = m.name
            if (Array.isArray(m.tags)) {
                nextTags[m.name] = {
                    tags: m.tags,
                    active_tags: Array.isArray(m.active_tags) ? m.active_tags : []
                }
            }
        }
        root._monitorTags = nextTags
        if (activeMon)
            root._activeMonitor = activeMon
        root._queueRebuild()
    }

    function _handleAllTagsLine(line) {
        const s = (line || "").trim()
        if (!s)
            return
        let obj
        try {
            obj = JSON.parse(s)
        } catch (e) {
            return
        }
        if (!Array.isArray(obj.all_tags))
            return

        const nextTags = Object.assign({}, root._monitorTags)
        for (const entry of obj.all_tags) {
            if (!entry || !entry.monitor || !Array.isArray(entry.tags))
                continue
            const activeTags = entry.tags.filter(t => t.is_active).map(t => t.index)
            nextTags[entry.monitor] = {
                tags: entry.tags,
                active_tags: activeTags
            }
        }
        root._monitorTags = nextTags
        root._queueRebuild()
    }

    function _rebuildState() {
        root._rebuildQueued = false

        const outputs = Quickshell.screens.map(s => s.name)
        const clients = root._clients || []
        const tagInfo = root._monitorTags || {}

        const focusedClient = clients.find(c => c.is_focused)
        let nextFocusedOutput = root._activeMonitor
            || (focusedClient ? focusedClient.monitor : "")
            || root.focusedOutput
            || (outputs.length > 0 ? outputs[0] : "")

        if (nextFocusedOutput && outputs.length > 0 && !outputs.includes(nextFocusedOutput)) {
            nextFocusedOutput = outputs[0]
        }

        const wsId = (out, idx) => (outputs.indexOf(out) + 1) * 100 + idx

        const wins = clients.map(c => {
            const info = tagInfo[c.monitor]
            const activeTags = info ? (info.active_tags || []) : []
            const tags = c.tags || []
            const tag = tags.find(t => activeTags.includes(t)) ?? tags[0]
            return Object.assign({}, c, {
                app_id: c.appid,
                output: c.monitor,
                workspace_id: tag !== undefined ? wsId(c.monitor, tag) : null
            })
        })

        const wsList = []
        for (const out of outputs) {
            const info = tagInfo[out]
            if (!info)
                continue

            const activeTags = info.active_tags || []
            let lastOccupied = 0
            for (const t of info.tags) {
                if (t.client_count > 0 && t.index > lastOccupied)
                    lastOccupied = t.index
            }

            for (const t of info.tags) {
                const isActive = t.is_active || activeTags.includes(t.index)
                if (root.hideEmptyWorkspaces
                        && t.client_count === 0
                        && !isActive
                        && !t.is_urgent
                        && t.index !== lastOccupied + 1)
                    continue

                const id = wsId(out, t.index)
                const inWs = wins.filter(w => w.workspace_id === id)
                const activeWin = inWs.find(w => w.is_focused) || inWs[0]

                wsList.push({
                    id: id,
                    idx: t.index,
                    name: null,
                    output: out,
                    is_active: isActive,
                    is_focused: isActive && out === nextFocusedOutput,
                    is_urgent: !!t.is_urgent,
                    active_window_id: activeWin ? activeWin.id : null,
                    client_count: t.client_count,
                    layout: t.layout
                })
            }
        }

        const snapshot = JSON.stringify([wsList, wins, nextFocusedOutput])
        if (snapshot === root._lastSnapshot)
            return
        root._lastSnapshot = snapshot

        root.focusedOutput = nextFocusedOutput
        root.workspaces = wsList
        root.windows = wins

        const focused = wins.find(w => w.is_focused) || null
        root.focusedWindow = focused
        root.focusedWindowId = focused ? focused.id : -1
    }

    function focusWorkspace(idx) {
        if (!root.enabled)
            return
        Quickshell.execDetached(["mmsg", "dispatch", "view," + String(idx)])
    }

    function focusWindow(id) {
        if (!root.enabled)
            return
        Quickshell.execDetached(["mmsg", "dispatch", "focusid", "client," + String(id)])
    }

    function cycleWorkspace(outputName, delta) {
        if (!root.enabled || !delta)
            return
        const out = outputName || root.focusedOutput
        const list = root.workspaces
            .filter(w => w.output === out && (w.is_active || w.is_urgent || w.active_window_id !== null))
            .sort((a, b) => a.idx - b.idx)
        if (list.length <= 1)
            return
        const curIdx = list.findIndex(w => w.is_active)
        const base = curIdx >= 0 ? curIdx : 0
        const target = list[(base + (delta > 0 ? 1 : -1) + list.length) % list.length]
        if (target)
            focusWorkspace(target.idx)
    }

    Process {
        id: clientsWatch
        command: ["mmsg", "watch", "all-clients"]
        running: root.enabled
        stdout: SplitParser {
            onRead: line => root._handleClientsLine(line)
        }
        onRunningChanged: {
            if (!running && root.enabled)
                restartTimer.start()
        }
    }

    Process {
        id: tagsWatch
        command: ["mmsg", "watch", "all-tags"]
        running: root.enabled
        stdout: SplitParser {
            onRead: line => root._handleAllTagsLine(line)
        }
        onRunningChanged: {
            if (!running && root.enabled)
                restartTimer.start()
        }
    }

    Process {
        id: monitorsWatch
        command: ["mmsg", "watch", "all-monitors"]
        running: root.enabled
        stdout: SplitParser {
            onRead: line => root._handleMonitorsLine(line)
        }
        onRunningChanged: {
            if (!running && root.enabled)
                restartTimer.start()
        }
    }

    Timer {
        id: restartTimer
        interval: 1000
        onTriggered: {
            if (!root.enabled)
                return
            for (const p of [clientsWatch, tagsWatch, monitorsWatch]) {
                if (!p.running)
                    p.running = true
            }
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            root._queueRebuild()
        }
    }
}
