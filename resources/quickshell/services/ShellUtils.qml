pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    // Centralized bar menu state: "" | "audio" | "bluetooth" | "network" | "notifications"
    property string activeMenu: ""
    property string menuOutput: ""
    property bool powerMenuOpen: false
    property string powerMenuOutput: ""
    property string copiedValue: ""

    signal lockRequested()

    readonly property bool anyMenuOpen: activeMenu !== ""

    readonly property string activeOutput: {
        const focused = Compositor.focusedOutput
        if (focused && Quickshell.screens.some(s => s.name === focused))
            return focused
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
    }

    function isTargetScreen(overrideOutput, screenName) {
        if (overrideOutput && Quickshell.screens.some(s => s.name === overrideOutput))
            return screenName === overrideOutput
        return screenName === root.activeOutput
    }

    function isMenuOpen(name) {
        return root.activeMenu === name
    }

    function isMenuScreen(name, screenName) {
        if (root.activeMenu !== name)
            return false
        if (root.menuOutput && Quickshell.screens.some(s => s.name === root.menuOutput))
            return screenName === root.menuOutput
        if (name === "notifications")
            return Notifications.isTargetScreen(screenName)
        return screenName === root.activeOutput
    }

    function keepBarRevealed(screenName) {
        if (!root.anyMenuOpen)
            return false
        return isMenuScreen(root.activeMenu, screenName)
    }

    function openMenu(name, outputName) {
        root.powerMenuOpen = false
        root.powerMenuOutput = ""
        root.menuOutput = outputName || ""
        root.activeMenu = name
    }

    function closeMenu(name) {
        if (!name || root.activeMenu === name) {
            root.activeMenu = ""
            root.menuOutput = ""
        }
    }

    function closeAllMenus() {
        root.activeMenu = ""
        root.menuOutput = ""
        root.powerMenuOpen = false
        root.powerMenuOutput = ""
    }

    function isPowerMenuScreen(screenName) {
        if (!root.powerMenuOpen)
            return false
        if (root.powerMenuOutput && Quickshell.screens.some(s => s.name === root.powerMenuOutput))
            return screenName === root.powerMenuOutput
        return screenName === root.activeOutput
    }

    function openPowerMenu(outputName) {
        root.activeMenu = ""
        root.menuOutput = ""
        root.powerMenuOutput = outputName || ""
        root.powerMenuOpen = true
    }

    function closePowerMenu() {
        root.powerMenuOpen = false
        root.powerMenuOutput = ""
    }

    function togglePowerMenu(outputName) {
        if (root.powerMenuOpen) {
            if (outputName && !isPowerMenuScreen(outputName)) {
                openPowerMenu(outputName)
            } else {
                closePowerMenu()
            }
        } else {
            openPowerMenu(outputName)
        }
    }

    function requestLock() {
        root.lockRequested()
    }

    function toggleMenu(name, outputName) {
        if (root.activeMenu === name) {
            if (outputName && !isMenuScreen(name, outputName)) {
                openMenu(name, outputName)
            } else {
                closeMenu(name)
            }
        } else {
            openMenu(name, outputName)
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

    function lookupDesktopEntry(id) {
        if (!id)
            return null
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) || null
    }

    function copyText(value) {
        if (!value)
            return
        Quickshell.execDetached(["wl-copy", "--", value])
        root.copiedValue = value
        copyResetTimer.restart()
    }

    Timer {
        id: copyResetTimer
        interval: 1500
        onTriggered: root.copiedValue = ""
    }
}
