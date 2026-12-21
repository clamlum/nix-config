import QtQuick
import Quickshell.Wayland
import Quickshell.Io
import "../"
import "../services" as Services

Item {
    id: root

    IdleMonitor {
        id: idleMonitor
        enabled: lock.locked && Config.lockAutohideTimeout > 0 && Config.lockAutohideOutputs.length > 0
        timeout: Config.lockAutohideTimeout
        respectInhibitors: false
    }

    WlSessionLock {
        id: lock

        onLockedChanged: {
            if (locked) {
                Services.Notifications.closeCenter()
                Services.Screencast.cancel()
            }
        }

        surface: LockSurface {
            lockContext: LockContext
            idle: lock.locked && idleMonitor.isIdle
        }
    }

    IpcHandler {
        target: "lock"
        function activate(): void { lock.locked = true }
        function forceUnlock(): void { lock.locked = false }
    }

    Connections {
        target: LockContext
        function onUnlocked() {
            lock.locked = false
        }
    }
}
