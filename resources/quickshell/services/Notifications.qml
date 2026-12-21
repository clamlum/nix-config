pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../"

Singleton {
    id: root

    property bool dnd: false
    property bool centerOpen: false
    property string centerOutput: ""
    property var entries: []
    property int clockTick: 0

    readonly property var popups: entries
        .filter(e => e && e.popup)
        .slice(0, Math.max(1, Config.notificationMaxPopups))

    readonly property int count: entries.length
    readonly property int unreadCount: entries.filter(e => e && !e.read).length
    readonly property bool hasReplyingPopup: popups.some(e => e && e.replying)

    readonly property string activeOutput: {
        const focused = Compositor.focusedOutput
        if (focused && Quickshell.screens.some(s => s.name === focused))
            return focused
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
    }

    function isTargetScreen(screenName) {
        if (Config.notificationOutputs.length > 0)
            return Config.notificationOutputs.includes(screenName)
        return screenName === activeOutput
    }

    function isCenterScreen(screenName) {
        if (root.centerOutput && Quickshell.screens.some(s => s.name === root.centerOutput))
            return screenName === root.centerOutput
        return isTargetScreen(screenName)
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: false
        actionsSupported: true
        actionIconsSupported: true
        imageSupported: true
        inlineReplySupported: true

        onNotification: notification => {
            root.handleIncoming(notification)
        }
    }

    Component {
        id: entryComponent

        QtObject {
            id: entry

            property var notification: null
            property int notificationId: -1
            property bool popup: false
            property bool read: false
            property bool hovered: false
            property bool replying: false
            property int timeoutMs: 0
            property int remainingMs: 0
            property real timestamp: Date.now()
            property bool closing: false

            readonly property string appName: notification?.appName || ""
            readonly property string appIcon: notification?.appIcon || ""
            readonly property string summary: notification?.summary || ""
            readonly property string body: notification?.body || ""
            readonly property string image: notification?.image || ""
            readonly property string desktopEntry: notification?.desktopEntry || ""
            readonly property int urgency: notification ? notification.urgency : NotificationUrgency.Normal
            readonly property var actions: notification ? notification.actions : []
            readonly property bool hasInlineReply: notification?.hasInlineReply ?? false
            readonly property string inlineReplyPlaceholder: notification?.inlineReplyPlaceholder || "Reply..."
            readonly property bool isTransient: notification?.transient ?? false
            readonly property bool resident: notification?.resident ?? false
            readonly property string category: (notification?.hints?.category ?? "").toString()

            readonly property real progress: timeoutMs > 0
                ? Math.max(0, Math.min(1, remainingMs / timeoutMs))
                : 0

            property Connections notifConnections: Connections {
                target: entry.notification
                function onClosed(reason) {
                    if (!entry.closing) {
                        root.removeEntry(entry, false)
                    }
                }
            }

            property Timer expireTimer: Timer {
                interval: 50
                repeat: true
                running: entry.popup && entry.timeoutMs > 0 && !entry.hovered && !entry.replying
                onTriggered: {
                    entry.remainingMs = Math.max(0, entry.remainingMs - interval)
                    if (entry.remainingMs <= 0) {
                        root.expirePopup(entry)
                    }
                }
            }
        }
    }

    Timer {
        id: relativeClock
        interval: 30000
        repeat: true
        running: root.centerOpen || root.popups.length > 0 || root.count > 0
        onTriggered: root.clockTick += 1
    }

    IpcHandler {
        target: "notifications"

        function toggleCenter(): void { root.toggleCenter() }
        function openCenter(): void { root.openCenter() }
        function closeCenter(): void { root.closeCenter() }
        function toggleDnd(): void { root.toggleDnd() }
        function setDnd(enabled: bool): void { root.setDnd(enabled) }
        function getDnd(): string { return root.dnd ? "on" : "off" }
        function dismissAll(): void { root.dismissAllPopups() }
        function clearAll(): void { root.clearAll() }
        function count(): int { return root.count }
        function status(): string {
            return JSON.stringify({
                count: root.count,
                unread: root.unreadCount,
                popups: root.popups.length,
                dnd: root.dnd,
                centerOpen: root.centerOpen
            })
        }
    }

    function computeTimeoutMs(notification, category) {
        if (!notification)
            return Config.notificationDefaultTimeout
        if (notification.urgency === NotificationUrgency.Critical)
            return 0
        if (category === "mpd")
            return 2000
        if (!Config.notificationIgnoreAppTimeout) {
            if (notification.expireTimeout === 0)
                return 0
            if (notification.expireTimeout > 0)
                return Math.round(notification.expireTimeout * 1000)
        }
        return Config.notificationDefaultTimeout
    }

    function handleIncoming(notification) {
        if (!notification)
            return

        notification.tracked = true
        const category = (notification.hints?.category ?? "").toString()
        const timeoutMs = computeTimeoutMs(notification, category)
        const isCritical = notification.urgency === NotificationUrgency.Critical
        const shouldPopup = !root.centerOpen && (!root.dnd || isCritical)

        // Replace matching notification ID or grouped category (e.g. mpd)
        const toDestroy = []
        const kept = root.entries.filter(e => {
            if (!e)
                return false
            const sameId = e.notificationId === notification.id || e.notification === notification
            const sameGroupedCategory = category === "mpd" && e.category === "mpd"
            if (sameId || sameGroupedCategory) {
                e.closing = true
                if (sameGroupedCategory && !sameId && e.notification) {
                    e.notification.dismiss()
                }
                toDestroy.push(e)
                return false
            }
            return true
        })

        const entry = entryComponent.createObject(root, {
            notification: notification,
            notificationId: notification.id,
            popup: shouldPopup,
            read: root.centerOpen,
            timeoutMs: timeoutMs,
            remainingMs: timeoutMs,
            timestamp: Date.now()
        })

        let next = [entry, ...kept]

        // Enforce maximum history size (drop oldest non-popup entries first)
        const maxHistory = Math.max(1, Config.notificationMaxHistory)
        while (next.length > maxHistory) {
            let dropIdx = -1
            for (let i = next.length - 1; i >= 0; i--) {
                if (!next[i].popup) {
                    dropIdx = i
                    break
                }
            }
            if (dropIdx < 0)
                dropIdx = next.length - 1
            const dropped = next.splice(dropIdx, 1)[0]
            dropped.closing = true
            if (dropped.notification)
                dropped.notification.expire()
            toDestroy.push(dropped)
        }

        root.entries = next
        for (const old of toDestroy) {
            Qt.callLater(() => old.destroy())
        }
    }

    function hydrateExisting() {
        if (!server.trackedNotifications)
            return
        const existing = server.trackedNotifications.values || []
        if (existing.length === 0)
            return

        const hydrated = []
        for (let i = existing.length - 1; i >= 0; i--) {
            const n = existing[i]
            if (!n || !n.lastGeneration || root.entries.some(e => e && (e.notification === n || e.notificationId === n.id)))
                continue
            const category = (n.hints?.category ?? "").toString()
            const timeoutMs = computeTimeoutMs(n, category)
            const entry = entryComponent.createObject(root, {
                notification: n,
                notificationId: n.id,
                popup: false,
                read: true,
                timeoutMs: timeoutMs,
                remainingMs: 0,
                timestamp: Date.now()
            })
            hydrated.push(entry)
        }

        if (hydrated.length > 0) {
            root.entries = [...hydrated, ...root.entries]
        }
    }

    function removeEntry(entry, notifyServer, useExpire) {
        if (!entry)
            return
        entry.closing = true
        entry.popup = false
        entry.replying = false

        const next = root.entries.filter(e => e !== entry)
        if (next.length !== root.entries.length) {
            root.entries = next
        }

        if (notifyServer && entry.notification) {
            if (useExpire)
                entry.notification.expire()
            else
                entry.notification.dismiss()
        }

        Qt.callLater(() => entry.destroy())
    }

    function dismiss(entry) {
        removeEntry(entry, true, false)
    }

    function dismissById(id) {
        const entry = root.entries.find(e => e && e.notificationId === id)
        if (entry)
            dismiss(entry)
    }

    function expirePopup(entry) {
        if (!entry)
            return
        entry.popup = false
        entry.hovered = false
        entry.replying = false
        if (entry.isTransient) {
            removeEntry(entry, true, true)
        } else {
            // Reassign array so bindings on popups re-evaluate immediately
            root.entries = root.entries.slice()
        }
    }

    function dismissAllPopups() {
        const toDrop = []
        for (const e of root.entries) {
            if (e && e.popup) {
                e.popup = false
                e.hovered = false
                e.replying = false
                if (e.isTransient)
                    toDrop.push(e)
            }
        }
        if (toDrop.length > 0) {
            for (const e of toDrop) {
                e.closing = true
                if (e.notification)
                    e.notification.expire()
            }
            root.entries = root.entries.filter(e => !toDrop.includes(e))
            for (const e of toDrop) {
                Qt.callLater(() => e.destroy())
            }
        } else {
            root.entries = root.entries.slice()
        }
    }

    function clearAll() {
        const prev = root.entries
        root.entries = []
        for (const e of prev) {
            if (!e)
                continue
            e.closing = true
            e.popup = false
            e.replying = false
            if (e.notification)
                e.notification.dismiss()
            Qt.callLater(() => e.destroy())
        }
    }

    function invokeAction(entry, action) {
        if (!entry || !action)
            return
        action.invoke()
        if (!entry.resident) {
            dismiss(entry)
        }
    }

    function invokeDefaultAction(entry) {
        if (!entry || !entry.actions)
            return false
        for (const act of entry.actions) {
            if (act && act.identifier === "default") {
                invokeAction(entry, act)
                return true
            }
        }
        return false
    }

    function sendInlineReply(entry, text) {
        if (!entry || !entry.notification || !entry.hasInlineReply)
            return
        const trimmed = (text || "").trim()
        if (!trimmed)
            return
        entry.notification.sendInlineReply(trimmed)
        entry.replying = false
        if (!entry.resident) {
            dismiss(entry)
        }
    }

    function markAllRead() {
        let changed = false
        for (const e of root.entries) {
            if (e && !e.read) {
                e.read = true
                changed = true
            }
        }
        if (changed)
            root.entries = root.entries.slice()
    }

    function toggleDnd() {
        setDnd(!root.dnd)
    }

    function setDnd(enabled) {
        root.dnd = !!enabled
        if (root.dnd) {
            dismissAllPopups()
        }
    }

    function openCenter(outputName) {
        Network.closeMenu()
        Bluetooth.closeMenu()
        Audio.closeMenu()
        root.centerOutput = outputName || ""
        root.centerOpen = true
        dismissAllPopups()
        markAllRead()
    }

    function closeCenter() {
        root.centerOpen = false
        root.centerOutput = ""
    }

    function toggleCenter(outputName) {
        if (root.centerOpen) {
            if (outputName && !isCenterScreen(outputName)) {
                openCenter(outputName)
            } else {
                closeCenter()
            }
        } else {
            openCenter(outputName)
        }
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

    function resolveAppIcon(entry) {
        if (!entry)
            return ""
        const direct = resolveIconSource(entry.appIcon)
        if (direct)
            return direct
        if (entry.desktopEntry) {
            const de = DesktopEntries.byId(entry.desktopEntry) || DesktopEntries.heuristicLookup(entry.desktopEntry)
            if (de && de.icon) {
                const resolved = resolveIconSource(de.icon)
                if (resolved)
                    return resolved
            }
        }
        if (entry.appName) {
            const de = DesktopEntries.heuristicLookup(entry.appName)
            if (de && de.icon) {
                const resolved = resolveIconSource(de.icon)
                if (resolved)
                    return resolved
            }
        }
        return ""
    }

    function resolveImage(entry) {
        if (!entry)
            return ""
        return resolveIconSource(entry.image)
    }

    function formatRelativeTime(ts, _tick) {
        const diffSec = Math.max(0, Math.floor((Date.now() - ts) / 1000))
        if (diffSec < 60)
            return "now"
        const diffMin = Math.floor(diffSec / 60)
        if (diffMin < 60)
            return diffMin + "m"
        const diffHr = Math.floor(diffMin / 60)
        if (diffHr < 24)
            return diffHr + "h"
        return Math.floor(diffHr / 24) + "d"
    }

    Connections {
        target: server.trackedNotifications
        function onValuesChanged() {
            root.hydrateExisting()
        }
    }

    Component.onCompleted: Qt.callLater(hydrateExisting)
}
