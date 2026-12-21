pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../"

Singleton {
    id: root

    property bool active: false
    property string targetOutput: ""
    property string responsePath: ""
    property int requestSeq: 0

    property string appId: ""
    property string appName: ""
    property string appIcon: ""
    property int requestedPersistMode: 0
    property int sourceTypes: 3
    property var outputs: []
    property var toplevels: []

    property bool rememberChoice: false

    readonly property bool canPersist: requestedPersistMode > 0
    readonly property bool hasMonitors: outputs.length > 0
    readonly property bool hasWindows: toplevels.length > 0

    readonly property string activeOutput: {
        const focused = Compositor.focusedOutput
        if (focused && Quickshell.screens.some(s => s.name === focused))
            return focused
        return Quickshell.screens.length > 0 ? Quickshell.screens[0].name : ""
    }

    function isTargetScreen(screenName) {
        if (root.targetOutput && Quickshell.screens.some(s => s.name === root.targetOutput))
            return screenName === root.targetOutput
        return screenName === root.activeOutput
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

    function resolveAppIcon(id) {
        if (!id)
            return ""
        const de = lookupDesktopEntry(id)
        if (de && de.icon) {
            const resolved = resolveIconSource(de.icon)
            if (resolved)
                return resolved
        }
        return resolveIconSource(id)
    }

    function resolveAppName(id) {
        if (!id)
            return "An application"
        const de = lookupDesktopEntry(id)
        if (de && de.name)
            return de.name
        return id
    }

    function sendResponse(fifoPath, payload) {
        if (!fifoPath)
            return
        writeProcComponent.createObject(root, {
            command: [
                "timeout", "2", "sh", "-c",
                "[ -p \"$2\" ] && printf '%s' \"$1\" > \"$2\"",
                "sh", payload, fifoPath
            ]
        })
    }

    function openRequest(requestPath, respPath) {
        if (root.responsePath) {
            sendResponse(root.responsePath, "")
            root.responsePath = ""
            root.active = false
        }

        if (!requestPath || !respPath)
            return

        root.requestSeq += 1
        const seq = root.requestSeq
        root.responsePath = respPath

        readProcComponent.createObject(root, {
            seq: seq,
            respPath: respPath,
            command: ["cat", requestPath]
        })
    }

    function applyRequest(seq, respPath, rawText) {
        if (seq !== root.requestSeq) {
            sendResponse(respPath, "")
            return
        }

        let data
        try {
            data = JSON.parse(rawText)
        } catch (e) {
            console.warn("Screencast: failed to parse chooser JSON:", e)
            cancel()
            return
        }

        const reqAppId = (data.app_id || "").toString()
        const reqPersist = Number(data.persist_mode) || 0
        const reqSourceTypes = Number(data.source_types) || 3

        const rawOutputs = Array.isArray(data.outputs) ? data.outputs : []
        const rawToplevels = Array.isArray(data.toplevels) ? data.toplevels : []

        const parsedOutputs = rawOutputs.map(o => {
            const name = (o.name || "").toString()
            const desc = (o.description || "").toString()
            const width = Number(o.width) || 0
            const height = Number(o.height) || 0
            const framerate = Number(o.framerate) || 0
            let spec = ""
            if (width > 0 && height > 0) {
                spec = `${width}×${height}`
                if (framerate > 0)
                    spec += ` · ${framerate} Hz`
            } else if (framerate > 0) {
                spec = `${framerate} Hz`
            }
            return {
                kind: "monitor",
                name: name,
                title: name,
                subtitle: desc,
                spec: spec,
                iconSource: "",
                targetValue: "Monitor: " + name,
                searchText: (name + " " + desc + " " + spec).toLowerCase()
            }
        })

        const parsedToplevels = rawToplevels.map(t => {
            const identifier = (t.identifier || "").toString()
            const tlAppId = (t.app_id || "").toString()
            const title = (t.title || "").toString()
            const friendlyApp = tlAppId ? resolveAppName(tlAppId) : ""
            const displayTitle = title || friendlyApp || identifier
            const displaySubtitle = friendlyApp && friendlyApp !== displayTitle
                ? (tlAppId && tlAppId.toLowerCase() !== friendlyApp.toLowerCase()
                    ? `${friendlyApp} (${tlAppId})`
                    : friendlyApp)
                : tlAppId
            return {
                kind: "window",
                identifier: identifier,
                appId: tlAppId,
                title: displayTitle,
                subtitle: displaySubtitle,
                spec: "",
                iconSource: resolveAppIcon(tlAppId),
                targetValue: "Window: " + identifier,
                searchText: (displayTitle + " " + friendlyApp + " " + tlAppId).toLowerCase()
            }
        })

        root.appId = reqAppId
        root.appName = resolveAppName(reqAppId)
        root.appIcon = resolveAppIcon(reqAppId)
        root.requestedPersistMode = reqPersist
        root.sourceTypes = reqSourceTypes
        root.outputs = parsedOutputs
        root.toplevels = parsedToplevels
        root.rememberChoice = reqPersist > 0 && Config.screencastDefaultRemember
        root.targetOutput = root.activeOutput
        root.active = true
    }

    function confirm(targetValue) {
        if (!targetValue) {
            cancel()
            return
        }
        const persistOut = (root.requestedPersistMode > 0 && root.rememberChoice)
            ? root.requestedPersistMode
            : 0
        const fifo = root.responsePath
        root.responsePath = ""
        root.active = false
        sendResponse(fifo, `${targetValue}\npersist=${persistOut}\n`)
    }

    function cancel() {
        const fifo = root.responsePath
        root.responsePath = ""
        root.active = false
        if (fifo)
            sendResponse(fifo, "")
    }

    Component {
        id: writeProcComponent
        Process {
            running: true
            onExited: destroy()
        }
    }

    Component {
        id: readProcComponent
        Process {
            id: proc
            property int seq: 0
            property string respPath: ""
            property bool handled: false

            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    proc.handled = true
                    root.applyRequest(proc.seq, proc.respPath, text)
                }
            }
            onExited: {
                if (!proc.handled && proc.seq === root.requestSeq) {
                    root.cancel()
                }
                proc.destroy()
            }
        }
    }

    IpcHandler {
        target: "screencast"
        function open(requestPath: string, responsePath: string): void {
            root.openRequest(requestPath, responsePath)
        }
        function cancel(): void {
            root.cancel()
        }
    }

    Component.onDestruction: {
        cancel()
    }
}
