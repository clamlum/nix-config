pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"
import "../services" as Services

Scope {
    id: root

    property bool active: false
    property bool instantHide: false
    property string icon: ""
    property string label: ""
    property int percent: 0
    property bool muted: false
    property bool showBar: true

    property bool ready: false
    property int lastSinkId: -1
    property int lastSinkLevel: -1
    property bool lastSinkMuted: false

    property int lastSourceId: -1
    property int lastSourceLevel: -1
    property bool lastSourceMuted: false

    property string lastPlayerBus: ""
    property int lastPlayerVolume: -1

    readonly property var defaultSink: Services.Audio.defaultSink
    readonly property int sinkLevel: Services.Audio.sinkLevel
    readonly property bool sinkMuted: Services.Audio.sinkMuted

    readonly property var defaultSource: Services.Audio.defaultSource
    readonly property int sourceLevel: Services.Audio.sourceLevel
    readonly property bool sourceMuted: Services.Audio.sourceMuted

    readonly property var activePlayer: Services.Mpris.player
    readonly property int playerVolume: (activePlayer && activePlayer.volumeSupported)
        ? Math.round(activePlayer.volume * 100)
        : -1

    function sinkIcon(level, isMuted) {
        if (isMuted)
            return level < 50 ? "󰸈" : "󰖁"
        if (level >= 75)
            return ""
        if (level >= 50)
            return ""
        if (level >= 25)
            return ""
        if (level > 0)
            return ""
        return ""
    }

    function brightnessIcon(level) {
        if (level >= 66)
            return "󰃠"
        if (level >= 33)
            return "󰃟"
        return "󰃞"
    }

    function showOsd(iconText, labelText, pct, isMuted, hasBar) {
        root.instantHide = false
        root.icon = iconText
        root.label = labelText
        root.percent = Math.max(0, Math.round(pct))
        root.muted = !!isMuted
        root.showBar = hasBar !== false
        root.active = true
        hideTimer.restart()
    }

    function hideOsd() {
        hideTimer.stop()
        root.active = false
    }

    function dismissOsd() {
        root.instantHide = true
        hideTimer.stop()
        root.active = false
    }

    function syncAudioState() {
        root.lastSinkId = root.defaultSink ? root.defaultSink.id : -1
        root.lastSinkLevel = root.sinkLevel
        root.lastSinkMuted = root.sinkMuted
        root.lastSourceId = root.defaultSource ? root.defaultSource.id : -1
        root.lastSourceLevel = root.sourceLevel
        root.lastSourceMuted = root.sourceMuted
        root.lastPlayerBus = root.activePlayer ? (root.activePlayer.dbusName || "") : ""
        root.lastPlayerVolume = root.playerVolume
    }

    function handleSinkChange() {
        const sid = root.defaultSink ? root.defaultSink.id : -1
        if (!root.ready || sid < 0 || sid !== root.lastSinkId) {
            root.lastSinkId = sid
            root.lastSinkLevel = root.sinkLevel
            root.lastSinkMuted = root.sinkMuted
            return
        }
        if (root.sinkLevel === root.lastSinkLevel && root.sinkMuted === root.lastSinkMuted)
            return
        root.lastSinkLevel = root.sinkLevel
        root.lastSinkMuted = root.sinkMuted
        if (Services.Audio.menuOpen)
            return
        root.showOsd(root.sinkIcon(root.sinkLevel, root.sinkMuted), "Volume", root.sinkLevel, root.sinkMuted, true)
    }

    function handleSourceChange() {
        const sid = root.defaultSource ? root.defaultSource.id : -1
        if (!root.ready || sid < 0 || sid !== root.lastSourceId) {
            root.lastSourceId = sid
            root.lastSourceLevel = root.sourceLevel
            root.lastSourceMuted = root.sourceMuted
            return
        }
        if (root.sourceLevel === root.lastSourceLevel && root.sourceMuted === root.lastSourceMuted)
            return
        root.lastSourceLevel = root.sourceLevel
        root.lastSourceMuted = root.sourceMuted
        if (Services.Audio.menuOpen)
            return
        root.showOsd(
            root.sourceMuted ? "" : "",
            "Microphone",
            root.sourceLevel,
            root.sourceMuted,
            true
        )
    }

    function handlePlayerVolumeChange() {
        const bus = root.activePlayer ? (root.activePlayer.dbusName || "") : ""
        const vol = root.playerVolume
        if (!root.ready || !bus || vol < 0 || bus !== root.lastPlayerBus || root.lastPlayerVolume < 0) {
            root.lastPlayerBus = bus
            root.lastPlayerVolume = vol
            return
        }
        if (vol === root.lastPlayerVolume)
            return
        root.lastPlayerVolume = vol
        const name = Services.Mpris.identity || "Media"
        const glyph = Services.Mpris.icon || ""
        root.showOsd(glyph, name, vol, false, true)
    }

    function parseBrightnessPct(raw) {
        const line = (raw || "").trim().split("\n")[0] || ""
        const parts = line.split(",")
        if (parts.length < 4)
            return -1
        const pct = parseInt(parts[3].replace("%", ""), 10)
        return isNaN(pct) ? -1 : pct
    }

    onDefaultSinkChanged: handleSinkChange()
    onSinkLevelChanged: handleSinkChange()
    onSinkMutedChanged: handleSinkChange()

    onDefaultSourceChanged: handleSourceChange()
    onSourceLevelChanged: handleSourceChange()
    onSourceMutedChanged: handleSourceChange()

    onActivePlayerChanged: handlePlayerVolumeChange()
    onPlayerVolumeChanged: handlePlayerVolumeChange()

    Timer {
        id: startupTimer
        interval: 1500
        running: true
        onTriggered: {
            root.syncAudioState()
            root.ready = true
        }
    }

    Timer {
        id: hideTimer
        interval: Config.osdTimeout
        onTriggered: root.active = false
    }

    Process {
        id: brightnessProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = root.parseBrightnessPct(text)
                if (pct >= 0)
                    root.showOsd(root.brightnessIcon(pct), "Brightness", pct, false, true)
            }
        }
    }

    Process {
        id: kbdBrightnessProc
        command: ["brightnessctl", "--device=kbd_backlight", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = root.parseBrightnessPct(text)
                if (pct >= 0)
                    root.showOsd("󰌌", "Keyboard", pct, false, true)
            }
        }
    }

    IpcHandler {
        target: "osd"

        function show(icon: string, label: string, percent: int, muted: bool): void {
            root.showOsd(icon, label, percent, muted, true)
        }

        function hide(): void {
            root.hideOsd()
        }

        function brightness(): void {
            if (brightnessProc.running)
                brightnessProc.running = false
            brightnessProc.running = true
        }

        function kbdBrightness(): void {
            if (kbdBrightnessProc.running)
                kbdBrightnessProc.running = false
            kbdBrightnessProc.running = true
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: osdWindow
            required property var modelData

            readonly property bool targeted: modelData.name === Services.ShellUtils.activeOutput
            readonly property bool shouldShow: targeted && root.active

            screen: modelData
            visible: shouldShow || card.opacity > 0

            anchors.bottom: true
            margins.bottom: 16 + (Config.barPosition === "bottom" ? Theme.barHeight : 0)

            implicitWidth: Config.osdWidth
            implicitHeight: card.implicitHeight
            color: "transparent"

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:osd"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: shouldShow ? null : emptyRegion

            Region {
                id: emptyRegion
            }

            Rectangle {
                id: card
                width: parent.width
                implicitHeight: contentRow.implicitHeight + 24
                height: implicitHeight
                radius: 0
                color: Theme.background
                border.width: 2
                border.color: root.muted ? Theme.inactive : Theme.secondary

                opacity: osdWindow.shouldShow ? 1 : 0
                Behavior on opacity {
                    enabled: !root.instantHide
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutQuad
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    cursorShape: Qt.PointingHandCursor
                    onPressed: root.dismissOsd()
                }

                RowLayout {
                    id: contentRow
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: 14
                        rightMargin: 14
                    }
                    spacing: 12

                    Text {
                        Layout.preferredWidth: 24
                        text: root.icon
                        color: root.muted ? Theme.inactive : Theme.primary
                        font {
                            family: Theme.font
                            pixelSize: 22
                        }
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: root.label
                                color: root.muted ? Theme.inactive : Theme.text
                                elide: Text.ElideRight
                                font {
                                    family: Theme.font
                                    pixelSize: 13
                                    bold: true
                                }
                            }

                            Text {
                                text: root.muted ? "Muted" : `${root.percent}%`
                                color: root.muted ? Theme.inactive : Theme.textSecondary
                                font {
                                    family: Theme.font
                                    pixelSize: 12
                                    bold: true
                                }
                            }
                        }

                        Rectangle {
                            visible: root.showBar
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6
                            radius: 0
                            color: Theme.surface

                            Rectangle {
                                anchors {
                                    left: parent.left
                                    top: parent.top
                                    bottom: parent.bottom
                                }
                                width: Math.round(parent.width * Math.max(0, Math.min(1, root.percent / 100)))
                                radius: 0
                                color: root.muted ? Theme.inactive : Theme.primary

                                Behavior on width {
                                    NumberAnimation {
                                        duration: 80
                                        easing.type: Easing.OutQuad
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
