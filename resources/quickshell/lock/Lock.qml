pragma ComponentBehavior: Bound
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
            Services.Notifications.lockVisible = locked
            if (locked) {
                Services.ShellUtils.closeAllMenus()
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
    }

    Connections {
        target: Services.ShellUtils
        function onLockRequested() {
            lock.locked = true
        }
    }

    Connections {
        target: LockContext
        function onUnlocked() {
            lock.locked = false
        }
    }
}
