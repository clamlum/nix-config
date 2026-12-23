pragma Singleton
import Quickshell
import QtQuick

Singleton {
    id: root

    readonly property string name: Mango.enabled ? "mango" : "unknown"
    readonly property var workspaces: Mango.workspaces
    readonly property var windows: Mango.windows
    readonly property var focusedWindow: Mango.focusedWindow
    readonly property int focusedWindowId: Mango.focusedWindowId
    readonly property string focusedOutput: Mango.focusedOutput

    function focusWorkspace(idx) {
        Mango.focusWorkspace(idx)
    }

    function focusWindow(id) {
        Mango.focusWindow(id)
    }

    function cycleWorkspace(outputName, delta) {
        Mango.cycleWorkspace(outputName, delta)
    }
}
